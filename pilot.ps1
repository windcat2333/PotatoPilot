param(
    [ValidateSet('build','install','play','status','test','strategy','report','observe')]
    [string]$Action = 'status',
    [string]$Game = 'D:\steam\steamapps\common\Brotato',
    [string]$Godot = "$env:TEMP\brotato-godot-test-35\Godot_v3.6.1-stable_win64.exe"
)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$steamApps = Split-Path (Split-Path $Game)
$mods = Join-Path $steamApps 'workshop/content/1942280/2931388196'
$botatoWorkshop = Join-Path $steamApps 'workshop/content/1942280/2965027290'
$zip = 'Local-PotatoPilot.zip'
$source = 'mods-unpacked/Local-PotatoPilot'
$dataDir = Join-Path $env:APPDATA 'Brotato'
$events = Join-Path $dataDir 'potato-pilot.jsonl'
function Get-BotatoConflict {
    $botato = Get-ChildItem -LiteralPath $botatoWorkshop, (Join-Path $Game 'mods') -File -ErrorAction SilentlyContinue |
        Where-Object Name -Match '^Pasha-AutoBattler.*\.zip$' | Select-Object -First 1
    if (-not $botato) { return }
    $profilesPath = Join-Path $dataDir 'mod_user_profiles.json'
    if (Test-Path -LiteralPath $profilesPath -PathType Leaf) {
        try {
            $profiles = Get-Content -LiteralPath $profilesPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $profile = $profiles.profiles.($profiles.current_profile)
            if ($profile.mod_list.'Pasha-AutoBattler'.is_active -is [bool] -and
                -not $profile.mod_list.'Pasha-AutoBattler'.is_active) { return }
        } catch {
            return "Found Botato at $($botato.FullName), but could not read the current Mod Loader profile: $($_.Exception.Message)"
        }
    }
    return "Found Botato at $($botato.FullName). Disable Pasha-AutoBattler in the current Brotato mod profile or unsubscribe before installing or playing PotatoPilot."
}
if ($Action -eq 'status') {
    Get-Process -Name Brotato -ErrorAction SilentlyContinue | Select-Object Id,MainWindowTitle
    Write-Output "Installed: $(Test-Path -LiteralPath (Join-Path $mods $zip))"
    $conflict = Get-BotatoConflict
    if ($conflict) { Write-Warning $conflict }
    if (Test-Path "$dataDir/logs/godot.log") {
        Select-String -Path "$dataDir/logs/godot.log" -Pattern 'PotatoPilot|SCRIPT ERROR' | Select-Object -Last 12 -ExpandProperty Line
    }
    if (Test-Path $events) {
        Write-Output "Last event file update: $((Get-Item $events).LastWriteTime)"
        Get-Content $events -Tail 6
    }
    $observeLog = Join-Path $dataDir 'potato-observer.jsonl'
    if (Test-Path -LiteralPath $observeLog) {
        Write-Output "Last observer log update: $((Get-Item -LiteralPath $observeLog).LastWriteTime)"
    }
    return
}
if ($Action -eq 'observe') {
    $observeLog = Join-Path $dataDir 'potato-observer.jsonl'
    if (-not (Test-Path -LiteralPath $observeLog)) { throw 'No observer events. Press F9 in game to observe a run first.' }
    $orows = @(Get-Content -LiteralPath $observeLog -Encoding UTF8 | ConvertFrom-Json)
    $start = 0
    for ($i = $orows.Count - 1; $i -ge 0; $i--) {
        if ($orows[$i].event -eq 'observe_start') { $start = $i; break }
    }
    $orows = $orows[$start..($orows.Count - 1)]
    $waves = @{}
    foreach ($r in $orows) {
        $w = [int]$r.wave
        if ($w -le 0) { continue }
        if (-not $waves.Contains($w)) {
            $waves[$w] = [ordered]@{ Wave = $w; MinHP = ''; MaxHP = ''; Damage = ''; Healing = ''; Collected = $null
                Peak = ''; Secs = ''; GoldIn = ''; GoldOut = ''; Rerolls = ''; Bought = @(); Upgrades = @() }
        }
        switch ($r.event) {
            'battle_summary' {
                $waves[$w].MinHP = $r.min_hp; $waves[$w].MaxHP = $r.max_hp; $waves[$w].Damage = $r.damage
                $waves[$w].Healing = $r.healing; $waves[$w].Collected = $r.collected_materials
                $waves[$w].Peak = $r.enemy_pressure.peak_alive; $waves[$w].Secs = [math]::Round([double]$r.duration)
            }
            'shop_enter' { $waves[$w].GoldIn = $r.gold }
            'shop_leave' { $waves[$w].GoldOut = $r.gold_out; $waves[$w].Rerolls = $r.rerolls; $waves[$w].Bought = @($r.bought) }
            'upgrade' { $waves[$w].Upgrades += $r.id }
        }
    }
    foreach ($k in ($waves.Keys | Sort-Object)) {
        $v = $waves[$k]
        [pscustomobject]@{
            Wave = $v.Wave; MinHP = $v.MinHP; MaxHP = $v.MaxHP; Damage = $v.Damage; Healing = $v.Healing
            Collected = $v.Collected; Peak = $v.Peak; Secs = $v.Secs; GoldIn = $v.GoldIn; GoldOut = $v.GoldOut
            Rerolls = $v.Rerolls; Bought = ($v.Bought -join ','); Upgrades = ($v.Upgrades -join ',')
        }
    }
    return
}
if ($Action -eq 'report') {
    if (-not (Test-Path $events)) { throw 'No pilot events. Enable F8 in game first.' }
    $rows = @(Get-Content $events -Encoding UTF8 | ConvertFrom-Json)
    for ($i = $rows.Count - 1; $i -gt 0; $i--) {
        if ($rows[$i].event -eq 'enabled') { break }
    }
    $rows = $rows[$i..($rows.Count - 1)]
    $rows | Group-Object wave | ForEach-Object {
        $wave = $_.Group
        $samples = @($wave | Where-Object event -eq 'battle')
        $summary = $wave | Where-Object event -eq 'battle_summary' | Select-Object -Last 1
        $enter = $wave | Where-Object event -eq 'shop_enter' | Select-Object -First 1
        if (-not $enter) { $enter = $wave | Where-Object name -eq 'Shop' | Select-Object -First 1 }
        $leave = $wave | Where-Object event -eq 'depart' | Select-Object -First 1
        $player = $wave | Where-Object { $null -ne $_.player_index } | Select-Object -Last 1
        $times = @($samples.us | Sort-Object)
        [pscustomobject]@{
            Wave = $_.Name
            Player = if ($player) { [int]$player.player_index + 1 }
            MinHP = if ($summary) { $summary.min_hp } elseif ($samples.Count) { ($samples.hp | Measure-Object -Minimum).Minimum }
            P95us = if ($summary) { $summary.p95_us } elseif ($times.Count) { $times[[math]::Ceiling($times.Count * 0.95) - 1] }
            Damage = $summary.damage
            Healing = $summary.healing
            Collected = $summary.collected_materials
            ShopMs = if ($null -ne $leave.shop_ms) { $leave.shop_ms } elseif ($enter -and $leave) { $leave.ms - $enter.ms }
            Gold = $wave[-1].gold
            Bought = ($wave | Where-Object event -eq 'buy').id -join ','
            LastEvent = $wave[-1].event
        }
    }
    return
}
if ($Action -eq 'test') {
    $suites = @(Get-ChildItem -LiteralPath tests -Filter '*.gd' -File | Sort-Object Name | Where-Object {
        Select-String -LiteralPath $_.FullName -Pattern '^\s*extends\s+SceneTree\b' -Quiet
    })
    if (-not $suites.Count) { throw 'No SceneTree test scripts found under tests.' }
    if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) { throw "Godot executable missing: $Godot" }
    $old = $env:APPDATA
    try {
        $env:APPDATA = $env:TEMP
        foreach ($suite in $suites) {
            Write-Output "Testing $($suite.Name)"
            $result = & $Godot --no-window --audio-driver Dummy --script "res://tests/$($suite.Name)" 2>&1 | Out-String
            Write-Output $result
            if ($LASTEXITCODE -ne 0 -or $result -match '\bERROR\b|(?m)^\s*FAIL\b' -or
                @([regex]::Matches($result, '(?m)^\s*PILOT failures:\s*0\s*$')).Count -ne 1 -or
                @([regex]::Matches($result, '(?m)^\s*PILOT failures:')).Count -ne 1) {
                throw "Pilot tests failed in $($suite.Name)"
            }
        }
    } finally { $env:APPDATA = $old }
    & (Join-Path $PSScriptRoot 'tests/package.ps1')
    return
}
$plan = Get-Content strategy.json -Raw -Encoding UTF8 | ConvertFrom-Json
if ($plan.weapon -cnotin 'auto','melee','ranged' -or $plan.risk -le 0 -or $null -eq $plan.reserve -or
    $plan.reserve -lt 0 -or $plan.avoid -isnot [array] -or $plan.weights -isnot [pscustomobject]) {
    throw 'Invalid strategy.json'
}
if ($Action -eq 'strategy') {
    $path = Join-Path $Game 'mods/pilot.json'
    if (-not (Test-Path $path)) { throw 'Install the pilot first.' }
    Copy-Item -LiteralPath strategy.json -Destination "$path.tmp"
    [IO.File]::Replace("$path.tmp", $path, [System.Management.Automation.Language.NullString]::Value)
    Write-Output 'Strategy updated. Applies on next scene or F8 activation.'
    return
}
if ($Action -ne 'build') {
    $conflict = Get-BotatoConflict
    if ($conflict) { throw $conflict }
    $exe = Join-Path $Game 'Brotato.exe'
    if (-not (Test-Path -LiteralPath $exe)) { throw "Missing $exe" }
    if (Get-Process -Name Brotato -ErrorAction SilentlyContinue) { throw 'Exit Brotato before updating the mod.' }
    if (-not (Test-Path "$mods/Darkly77-Brotils.zip")) { throw "Steam subscription Brotils missing at $mods" }
}
New-Item -ItemType Directory -Force -Path dist | Out-Null
Add-Type -AssemblyName System.IO.Compression.FileSystem
$target = Join-Path $PSScriptRoot "dist/$zip"
$backup = Join-Path $PSScriptRoot 'dist/Local-PotatoPilot-1.0.1.zip'
$originalHash = '441EE1B2CAC59483FFD2AF0AFC23812B859A9E3327A802C0C89462E6B81FA986'
if ((Test-Path -LiteralPath $target -PathType Leaf) -and (Get-FileHash -LiteralPath $target).Hash -eq $originalHash) {
    if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $target -Destination $backup }
    if ((Get-FileHash -LiteralPath $backup).Hash -ne $originalHash) { throw "Invalid preserved package: $backup" }
}
$names = @('manifest.json', 'mod_main.gd', 'movement.gd', 'brain.gd', 'survival.gd', 'advisor.gd', 'observer.gd',
    'economy.gd', 'shopping.gd', 'LICENSE-Botato.txt', 'strategy.json')
$names += Get-ChildItem -LiteralPath "$source/coop" -Filter '*.gd' -File | Sort-Object Name | ForEach-Object { "coop/$($_.Name)" }
$names += Get-ChildItem -LiteralPath "$source/builds" -Filter '*.json' -File | Sort-Object Name | ForEach-Object { "builds/$($_.Name)" }
$staged = Join-Path $PSScriptRoot ("dist/.$zip-" + [guid]::NewGuid())
try {
    $archive = [IO.Compression.ZipFile]::Open($staged, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in $names) {
            $file = if ($name -eq 'strategy.json') { $name } else { "$source/$name" }
            $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, (Resolve-Path -LiteralPath $file).Path, "$source/$name")
        }
    } finally { $archive.Dispose() }
    if (Test-Path -LiteralPath $target) {
        [IO.File]::Replace($staged, $target, [System.Management.Automation.Language.NullString]::Value)
    } else {
        [IO.File]::Move($staged, $target)
    }
} finally {
    if (Test-Path -LiteralPath $staged) { Remove-Item -LiteralPath $staged }
}
Write-Output "Built $target"
if ($Action -eq 'build') { return }
Copy-Item -LiteralPath $target -Destination $mods
New-Item -ItemType Directory -Force -Path "$Game/mods" | Out-Null
Copy-Item -LiteralPath strategy.json -Destination "$Game/mods/pilot.json"
if ((Get-FileHash $target).Hash -ne (Get-FileHash "$mods/$zip").Hash) { throw 'Mod checksum mismatch' }
Write-Output "Installed $mods/$zip"
if ($Action -eq 'play') {
    Start-Process -FilePath (Join-Path (Split-Path $steamApps) 'steam.exe') -ArgumentList '-applaunch','1942280','--potato-pilot' -WindowStyle Hidden
}
