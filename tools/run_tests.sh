#!/usr/bin/env bash
# run_tests.sh — run the GUT headless test suite for Terra Tails (M0).
#
# Usage: from ANY directory:  tools/run_tests.sh [godot-exe]
# - Resolves the project root relative to this script's location (tools/..).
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

"$GODOT" --headless --path "$PROJECT_ROOT" -s addons/gut/gut_cmdln.gd -- -gdir=tests -gexit
CODE=$?

echo
if [ "$CODE" -eq 0 ]; then
	echo "RESULT: PASS (exit 0)"
else
	echo "RESULT: FAIL (exit $CODE)"
fi
exit "$CODE"
