#!/bin/sh
# Runs the headless tests and fails unless the runner itself ran to its summary line.
# Godot exits 0 when it cannot parse run_tests.gd itself, so the exit code alone is not enough.
# Usage: game/tests/run_tests.sh   (GODOT=/path/to/Godot to override)
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.." || exit 1
OUT="$("$GODOT" --headless --path . --script res://tests/run_tests.gd 2>&1)"
CODE=$?
echo "$OUT"
if [ $CODE -ne 0 ]; then exit $CODE; fi
echo "$OUT" | grep -Eq '^[0-9]+ passed, 0 failed' || { echo "FAIL: the test runner did not finish (no summary line)"; exit 1; }
