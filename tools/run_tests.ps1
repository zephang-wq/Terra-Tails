# run_tests.ps1  --  run the GUT headless test suite for Terra Tails.
#
# Usage: from ANY directory:
#   powershell -ExecutionPolicy Bypass -File .\tools\run_tests.ps1 [-Godot <path>]
#
# - Resolves the project root relative to this script's location (tools/..).
# - First runs `godot --headless --import` to build the .godot/ class cache
#   (a fresh checkout has none; without it headless Godot silently exits 0
#   running nothing, so a naive exit-code check reports a false PASS).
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

# Build the .godot class cache / imported resources first. A fresh checkout has
# none, and headless Godot with no cache silently exits 0 without running the
# script (autoloads never resolve) -- so we MUST import before trusting GUT's
# exit code. --import may exit non-zero on import warnings; that is harmless.
Write-Host "Building class cache (godot --headless --import)..." -ForegroundColor DarkCyan
& $Godot --headless --path $projectRoot --import
$importCode = $LASTEXITCODE
if ($importCode -ne 0) {
	Write-Warning "--import exited $importCode (often just import warnings); continuing to GUT."
}
Write-Host ""

# Capture GUT's output. Drop to Continue for the native call so a non-zero exit
# + stderr doesn't raise a terminating NativeCommandError under PS 5.1.
$prevEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$out = (& $Godot --headless --path $projectRoot -s $gutCmdln -- -gdir=tests -gexit 2>&1 | Out-String)
$code = $LASTEXITCODE
$ErrorActionPreference = $prevEap
Write-Host $out

# Self-verification: GUT must have ACTUALLY executed. A headless Godot with no
# .godot class cache exits 0 WITHOUT running the script, so a bare exit-0 is
# NOT proof the tests ran. Require GUT's run summary in the output; otherwise
# refuse to report PASS (kills the false-green class on any platform).
$plain = $out -replace "`e\[[0-9;]*m", ""
if ($plain -notmatch 'Totals|GUT version|Passing Tests|Failing Tests|All tests passed') {
	Write-Error "RESULT: ABORT (exit 3) -- GUT produced no test summary; refusing to report PASS (likely no-cache silent exit)."
	exit 3
}

Write-Host ""
if ($code -eq 0) {
	Write-Host "RESULT: PASS (exit 0)" -ForegroundColor Green
} else {
	Write-Host "RESULT: FAIL (exit $code)" -ForegroundColor Red
}
exit $code
