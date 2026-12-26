[CmdletBinding()]
param(
    [ValidateRange(69,72)][int]$Stage = 69,
    [ValidateSet('aim','straight','passive')][string]$Mode = 'aim',
    [int]$Seed = 731,
    [ValidateSet('320x568','360x800','390x844','720x1280','768x1024')][string]$Viewport = '360x800',
    [string]$GodotExecutable = 'godot'
)

$ErrorActionPreference = 'Stop'
$engine = Get-Command -Name $GodotExecutable -CommandType Application | Select-Object -First 1
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$profileRoot = Join-Path ([IO.Path]::GetTempPath()) ('expedition-qa-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $profileRoot

# Only the Godot child process gets the temporary user directories.
$start = New-Object System.Diagnostics.ProcessStartInfo
$start.FileName = $engine.Source
$start.WorkingDirectory = $project
$start.UseShellExecute = $false
$start.Arguments = '--headless --quiet --max-fps 60 --quit-after 21600 ' +
    "--script res://tools/expedition_qa/journey.gd -- $Stage $Seed $Mode $Viewport"
foreach ($name in 'APPDATA','LOCALAPPDATA','USERPROFILE','TEMP','TMP','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME','EXPEDITION_QA_ROOT') {
    $start.EnvironmentVariables[$name] = $profileRoot
}

$process = [Diagnostics.Process]::Start($start)
$process.WaitForExit()
$report = Join-Path $profileRoot 'result.json'
$engineLogs = Get-ChildItem -LiteralPath $profileRoot -File -Recurse -Filter 'godot.log'
if ($engineLogs | Select-String -Pattern '^SCRIPT ERROR:' -Quiet) {
    throw "Expedition $Stage reported a script error."
}
if ($process.ExitCode -ne 0 -or !(Test-Path -LiteralPath $report)) {
    throw "Expedition $Stage QA failed (exit $($process.ExitCode))."
}
Get-Content -LiteralPath $report -Raw -Encoding UTF8
