param([string]$File = (Join-Path $PSScriptRoot 'model.env'))
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $File -PathType Leaf)) { throw "Missing config file: $File" }
$config = @{}
foreach ($line in Get-Content -LiteralPath $File -Encoding UTF8) {
    $trim = $line.Trim()
    if (-not $trim -or $trim.StartsWith('#')) { continue }
    $eq = $trim.IndexOf('=')
    if ($eq -lt 1) { continue }
    $config[$trim.Substring(0, $eq).Trim()] = $trim.Substring($eq + 1).Trim()
}
foreach ($required in 'POTATO_API_BASE', 'POTATO_MODEL', 'POTATO_API_KEY') {
    if (-not $config[$required]) { throw "Fill $required in $File first" }
}
if ($config['POTATO_API_BASE'] -notmatch '^https://') { throw 'POTATO_API_BASE must start with https://' }
if ($config['POTATO_THINKING'] -and $config['POTATO_THINKING'] -notin 'enabled', 'disabled') {
    throw 'POTATO_THINKING must be enabled or disabled'
}
foreach ($key in $config.Keys) {
    [Environment]::SetEnvironmentVariable($key, $config[$key], 'User')
}
Write-Output "User environment variables updated: $($config.Keys -join ', ')"
Write-Output "POTATO_API_BASE=$($config['POTATO_API_BASE'])"
Write-Output "POTATO_MODEL=$($config['POTATO_MODEL'])"
if ($config['POTATO_THINKING']) { Write-Output "POTATO_THINKING=$($config['POTATO_THINKING'])" }
Write-Output "POTATO_API_KEY=$($config['POTATO_API_KEY'].Substring(0, [Math]::Min(5, $config['POTATO_API_KEY'].Length)))...(hidden)"
Write-Output 'Quit and restart Steam and Brotato so the game process inherits the new environment.'