$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$fixture = Join-Path $PSScriptRoot ('.package-test-' + [guid]::NewGuid())
$appData = $env:APPDATA
$source = 'mods-unpacked/Local-PotatoPilot'
$originalHash = '441EE1B2CAC59483FFD2AF0AFC23812B859A9E3327A802C0C89462E6B81FA986'

Push-Location -LiteralPath $root
try {
    $oldPackage = Get-Item -LiteralPath 'dist/Local-PotatoPilot-1.0.1.zip', 'dist/Local-PotatoPilot.zip' -ErrorAction SilentlyContinue |
        Where-Object { (Get-FileHash -LiteralPath $_.FullName).Hash -eq $originalHash } | Select-Object -First 1
    if (-not $oldPackage) { throw 'The known 1.0.1 package for the rollback test is missing' }
    $null = New-Item -ItemType Directory -Path "$fixture/dist", "$fixture/mods-unpacked", "$fixture/tests"
    Copy-Item -LiteralPath 'pilot.ps1', 'strategy.json' -Destination $fixture
    Copy-Item -LiteralPath $source -Destination "$fixture/mods-unpacked" -Recurse
    Copy-Item -LiteralPath $oldPackage.FullName -Destination "$fixture/dist/Local-PotatoPilot.zip"
    'test' | Set-Content -LiteralPath "$fixture/$source/unpublished.gd"
    'test' | Set-Content -LiteralPath "$fixture/$source/builds/notes.txt"
    'test' | Set-Content -LiteralPath "$fixture/$source/coop/notes.json"
    $pilot = Join-Path $fixture 'pilot.ps1'
    & $pilot build
    if ((Get-FileHash -LiteralPath "$fixture/dist/Local-PotatoPilot-1.0.1.zip").Hash -ne $originalHash) {
        throw 'Building 2.0 must preserve the original 1.0.1 package byte-for-byte'
    }
    $archive = [IO.Compression.ZipFile]::OpenRead("$fixture/dist/Local-PotatoPilot.zip")
    try {
        $mustShip = @('manifest.json','mod_main.gd','brain.gd','movement.gd','survival.gd','shopping.gd','economy.gd',
            'advisor.gd','observer.gd','LICENSE-Botato.txt','strategy.json','builds/well_rounded.json','coop/slots.gd')
        $mustShip += Get-ChildItem -LiteralPath "$fixture/$source/coop" -Filter '*.gd' -File | ForEach-Object { "coop/$($_.Name)" }
        $mustShip += Get-ChildItem -LiteralPath "$fixture/$source/builds" -Filter '*.json' -File | ForEach-Object { "builds/$($_.Name)" }
        $expected = @($mustShip | Sort-Object -Unique | ForEach-Object { "$source/$_" })
        if (Compare-Object -ReferenceObject $expected -DifferenceObject @($archive.Entries.FullName) -CaseSensitive) {
            throw 'The mod ZIP must contain every runtime asset and exclude unpublished files'
        }
        $reader = [IO.StreamReader]::new($archive.GetEntry("$source/LICENSE-Botato.txt").Open())
        try {
            $license = $reader.ReadToEnd()
            if ($license -cne (Get-Content -LiteralPath "$fixture/$source/LICENSE-Botato.txt" -Raw) -or
                $license -notmatch 'Copyright \(c\) 2023 boardengineer') { throw 'The original MIT license must be included in full' }
        } finally { $reader.Dispose() }
    } finally { $archive.Dispose() }

    $game = Join-Path $fixture 'steamapps/common/Brotato'
    $workshop = Join-Path $fixture 'steamapps/workshop/content/1942280/2965027290'
    $env:APPDATA = Join-Path $fixture 'appdata'
    $null = New-Item -ItemType Directory -Path $game, $workshop, "$env:APPDATA/Brotato"
    'workshop fixture' | Set-Content -LiteralPath "$workshop/Pasha-Autobattler.zip"
    $workshopHash = (Get-FileHash -LiteralPath "$workshop/Pasha-Autobattler.zip").Hash
    try {
        & $pilot install -Game $game
        throw 'Install should fail before writing whenever the subscribed Botato has not been disabled'
    } catch {
        if ($_.Exception.Message -notmatch 'Disable Pasha-AutoBattler') { throw }
    }
    '{"current_profile":"default","profiles":{"default":{"mod_list":{"Pasha-AutoBattler":{"is_active":false}}}}}' |
        Set-Content -LiteralPath "$env:APPDATA/Brotato/mod_user_profiles.json"
    $status = & $pilot status -Game $game 3>&1 | Out-String
    if ($status -match 'Found Botato' -or (Get-FileHash -LiteralPath "$workshop/Pasha-Autobattler.zip").Hash -ne $workshopHash) {
        throw 'An explicitly disabled Botato must stay subscribed and leave the PotatoPilot launcher usable'
    }
    @'
{"event":"enabled","wave":1,"ms":10}
{"event":"shop_enter","wave":1,"player_index":1,"ms":100}
{"event":"depart","wave":1,"player_index":1,"ms":900,"shop_ms":790}
{"event":"shop_enter","wave":2,"player_index":1,"ms":1000}
{"event":"depart","wave":2,"player_index":1,"ms":1600}
{"event":"scene","name":"Shop","wave":3,"ms":2100}
{"event":"depart","wave":3,"ms":2850}
'@ | Set-Content -LiteralPath "$env:APPDATA/Brotato/potato-pilot.jsonl"
    $report = @(& $pilot report -Game $game)
    if ($report[0].Player -ne 2 -or $report[0].ShopMs -ne 790 -or $report[1].ShopMs -ne 600 -or $report[2].ShopMs -ne 750) {
        throw 'Reports must time P2 shopping by its recorded duration or shop_enter and still support legacy solo logs'
    }

    'extends SceneTree' | Set-Content -LiteralPath "$fixture/tests/broken.gd"
    @'
    Write-Output 'SCRIPT ERROR: broken fixture'
    Write-Output 'PILOT failures: 0'
    exit 0
'@ | Set-Content -LiteralPath "$fixture/godot.ps1"
    try {
        $null = & $pilot test -Godot "$fixture/godot.ps1"
        throw 'A Godot script error must fail the test runner even when it exits zero and prints success'
    } catch {
        if ($_.Exception.Message -notmatch 'Pilot tests failed in broken.gd') { throw }
    }
    Write-Output 'PACKAGE tests passed'
} finally {
    $env:APPDATA = $appData
    Pop-Location
    if (Test-Path -LiteralPath $fixture) {
        $resolved = (Resolve-Path -LiteralPath $fixture).Path
        if ($resolved -ne $fixture -or (Split-Path -Parent $resolved) -ne $PSScriptRoot) {
            throw "Unexpected test fixture path: $resolved"
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
