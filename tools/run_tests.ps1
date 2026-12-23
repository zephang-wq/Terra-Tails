# run_tests.ps1  --  run the GUT headless test suite for Terra Tails (M0).
#
# Usage: from ANY directory:
#   powershell -ExecutionPolicy Bypass -File .\tools\run_tests.ps1 [-Godot <path>]
#
# - Resolves the project root relative to this script's location (tools/..).
# - Runs GUT via addons/gut/gut_cmdln.gd over res://tests with -gexit.
# - Prints GUT's full summary; exits non-zero if any test fails.
param(
	[string]$Godot = $env:GODOT_PATH
)

$ErrorActionPreference = "Stop"

$toolsDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $toolsDir

if (-not $Godot) {
	$defaultExe = Join-Path $env:LOCALAPPDATA "Godot\Godot_v4.8-stable_win64_console.exe"
	if (Test-Path $defaultExe) { $Godot = $defaultExe }
}
if (-not $Godot -or -not (Test-Path $Godot)) {
	Write-Error "Godot executable not found. Pass -Godot <path> or set $env:GODOT_PATH."
}

$gutCmdln = "addons/gut/gut_cmdln.gd"
if (-not (Test-Path (Join-Path $projectRoot $gutCmdln))) {
	Write-Error "GUT addon missing at $gutCmdln"
}

Write-Host "Terra Tails  --  GUT headless test run" -ForegroundColor Cyan
Write-Host "  godot:   $Godot"
Write-Host "  project: $projectRoot"
Write-Host ""

& $Godot --headless --path $projectRoot -s $gutCmdln -- -gdir=tests -gexit
$code = $LASTEXITCODE

Write-Host ""
if ($code -eq 0) {
	Write-Host "RESULT: PASS (exit 0)" -ForegroundColor Green
} else {
	Write-Host "RESULT: FAIL (exit $code)" -ForegroundColor Red
}
exit $code
