#!/usr/bin/env bash
# Builds the playtest builds: game/export/DeepVigil-macOS.zip and game/export/DeepVigil-Windows.zip.
# Reads: the game sources, git HEAD, the Godot binary and its export templates.
# Writes: game/build_info.json (version stamp read by the game; removed again at the end) and game/export/.
#   The macOS build is then signed and notarized by tools/sign_macos.sh (its only network use:
#   Apple's notary service, when the keychain profile exists).
# Does NOT touch: git state, or itch.io (uploading is a separate, manual butler step).
#
# Usage: game/tools/export.sh            (GODOT=/path/to/Godot to override the binary;
#                                          signing options: see tools/sign_macos.sh)
set -euo pipefail
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
GAME="$(cd "$(dirname "$0")/.." && pwd)"
cd "$GAME"

echo "== tests"
TEST_OUT="$("$GODOT" --headless --path . --script res://tests/run_tests.gd 2>&1)" || { echo "$TEST_OUT" | grep -E "FAIL|passed"; echo "tests failed; not exporting"; exit 1; }
echo "$TEST_OUT" | grep -E "passed"

COMMIT="$(git rev-parse --short HEAD)"
DIRTY=""
[ -n "$(git status --porcelain --untracked-files=no -- . 2>/dev/null)" ] && DIRTY="-dirty"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
printf '{"version": "%s", "commit": "%s%s", "built": "%s"}\n' "$VERSION" "$COMMIT" "$DIRTY" "$(date -u +%Y-%m-%dT%H:%MZ)" > build_info.json
echo "== build $VERSION ($COMMIT$DIRTY)"

rm -rf export && mkdir -p export/windows
"$GODOT" --headless --path . --export-release "macOS" export/DeepVigil-macOS.zip
"$GAME/tools/sign_macos.sh" export/DeepVigil-macOS.zip
"$GODOT" --headless --path . --export-release "Windows" export/windows/DeepVigil.exe
(cd export/windows && zip -qr ../DeepVigil-Windows.zip .)
echo "$VERSION+$COMMIT$DIRTY" > export/userversion.txt
echo "== done"
ls -lh export/*.zip
rm -f build_info.json   # the stamp belongs to the exported builds only; editor runs report "dev"
