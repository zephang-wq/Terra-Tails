#!/usr/bin/env bash
# run_tests.sh — run the GUT headless test suite for Terra Tails.
#
# Usage: from ANY directory:  tools/run_tests.sh [godot-exe]
# - Resolves the project root relative to this script's location (tools/..).
# - First runs `godot --headless --import` to build the .godot/ class cache
#   (a fresh checkout has none; without it headless Godot silently exits 0
#   running nothing, so a naive exit-code check reports a false PASS).
# - Runs GUT via addons/gut/gut_cmdln.gd over res://tests with -gexit.
# - Prints GUT's full summary; exits non-zero if any test fails.
set -u

TOOLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$TOOLS_DIR")"

GODOT="${1:-${GODOT_PATH:-godot}}"
if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
	echo "error: godot executable not found ('$GODOT'). Pass the path as \$1 or set GODOT_PATH." >&2
	exit 2
fi

if [ ! -f "$PROJECT_ROOT/addons/gut/gut_cmdln.gd" ]; then
	echo "error: GUT addon missing in $PROJECT_ROOT/addons/gut" >&2
	exit 2
fi

echo "Terra Tails — GUT headless test run"
echo "  godot:   $GODOT"
echo "  project: $PROJECT_ROOT"
echo

# Build the .godot class cache / imported resources first. A fresh checkout has
# none, and headless Godot with no cache silently exits 0 without running the
# script (autoloads never resolve) -- so we MUST import before trusting GUT's
# exit code. --import may exit non-zero on import warnings; that is harmless.
echo "Building class cache (godot --headless --import)..."
"$GODOT" --headless --path "$PROJECT_ROOT" --import >/dev/null 2>&1
IMPORT_CODE=$?
if [ "$IMPORT_CODE" -ne 0 ]; then
	echo "  note: --import exited $IMPORT_CODE (often just import warnings); continuing to GUT."
fi
echo

OUT="$( "$GODOT" --headless --path "$PROJECT_ROOT" -s addons/gut/gut_cmdln.gd -- -gdir=tests -gexit 2>&1 )"
CODE=$?
printf '%s\n' "$OUT"

# Self-verification: GUT must have ACTUALLY executed. A headless Godot with no
# .godot class cache exits 0 WITHOUT running the script, so a bare exit-0 is
# NOT proof the tests ran. Require GUT's run summary in the output (any of the
# markers below); otherwise refuse to report PASS. This kills the false-green
# class on any platform, even if a failed --import above was silently tolerated.
if ! printf '%s' "$OUT" | sed 's/\x1b\[[0-9;]*m//g' | grep -qE 'Totals|GUT version|Passing Tests|Failing Tests|All tests passed'; then
	echo "RESULT: ABORT (exit 3) -- GUT produced no test summary; refusing to report PASS (likely no-cache silent exit)." >&2
	exit 3
fi

echo
if [ "$CODE" -eq 0 ]; then
	echo "RESULT: PASS (exit 0)"
else
	echo "RESULT: FAIL (exit $CODE)"
fi
exit "$CODE"
