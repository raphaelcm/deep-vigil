#!/usr/bin/env bash
# Signs, notarizes and staples the macOS playtest build, so testers get no Gatekeeper warning.
# Reads: a macOS build zip from Godot (default game/export/DeepVigil-macOS.zip); a Developer ID
#   identity in the login keychain; a notarytool keychain profile.
# Writes: the same zip, replaced by the signed (and, when the profile exists, notarized and
#   stapled) app; prints spctl and stapler results. With a notary profile it uploads the zip to
#   Apple's notary service, and to nowhere else.
# Does NOT touch: the Godot export, the Windows build, git, or credentials. No Apple ID, password
#   or key is read or printed here; they stay in the keychain profile.
#
# Usage: game/tools/sign_macos.sh [build.zip]
#   DEEPVIGIL_SIGN_IDENTITY   codesigning identity (default below)
#   DEEPVIGIL_NOTARY_PROFILE  notarytool keychain profile (default "deepvigil"; empty = sign only)
#
# Signing happens here, after export, not in the export preset: notarization and stapling have to
# run after Godot anyway (Godot's own notarization cannot use a keychain profile), the identity is
# per machine while the preset is committed, and one step then owns the whole chain of trust.
# The preset keeps ad-hoc signing, so a build made without the identity still runs on Apple Silicon.
#
# Entitlements: none. GDScript runs in an interpreter (no JIT), the game loads no GDExtension or
# other dylib, and uses no microphone or camera, so the hardened runtime needs no exceptions.
set -euo pipefail
IDENTITY="${DEEPVIGIL_SIGN_IDENTITY-Developer ID Application: Raphael Crawford-Marks (UFVW6X98AB)}"
PROFILE="${DEEPVIGIL_NOTARY_PROFILE-deepvigil}"
GAME="$(cd "$(dirname "$0")/.." && pwd)"
Z="${1:-$GAME/export/DeepVigil-macOS.zip}"
ZIP="$(cd "$(dirname "$Z")" && pwd)/$(basename "$Z")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

warn() { printf '\n!! %s\n\n' "$*" >&2; }

ditto -x -k "$ZIP" "$WORK/app"
APP="$(find "$WORK/app" -maxdepth 1 -name '*.app' | head -1)"
[ -n "$APP" ] || { echo "no .app in $ZIP"; exit 1; }

if ! security find-identity -v -p codesigning | grep -qF "\"$IDENTITY\""; then
	warn "NOT SIGNED: identity \"$IDENTITY\" is not in the keychain. The build stays ad-hoc signed; testers will see the Gatekeeper warning."
	exit 0
fi

echo "== signing with $IDENTITY"
codesign --force --timestamp --options runtime --sign "$IDENTITY" "$APP"
codesign --verify --strict --deep --verbose=2 "$APP"
ditto -c -k --keepParent "$APP" "$ZIP"

notarized=0
if [ -z "$PROFILE" ]; then
	warn "NOT NOTARIZED: DEEPVIGIL_NOTARY_PROFILE is empty. Signed only; testers will still see a Gatekeeper warning."
elif ioreg -n Root -d1 -a 2>/dev/null | grep -A1 IOConsoleLocked | grep -q true; then
	# notarytool keeps its profile in a keychain that only opens while the Mac is unlocked; while
	# the screen is locked it reports the profile as "not found" even though it is there.
	warn "NOT NOTARIZED: the Mac's screen is locked, so the notary profile \"$PROFILE\" can't be read. Unlock the Mac and run: game/tools/sign_macos.sh"
elif ! xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1; then
	warn "NOT NOTARIZED: notarytool keychain profile \"$PROFILE\" is missing or cannot sign in. Signed only; testers will still see a Gatekeeper warning. Create it with: xcrun notarytool store-credentials $PROFILE"
else
	echo "== notarizing (uploads the build to Apple's notary service; usually a few minutes)"
	xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait --output-format json > "$WORK/notary.json" || true
	STATUS="$(plutil -extract status raw "$WORK/notary.json" 2>/dev/null || echo unknown)"
	ID="$(plutil -extract id raw "$WORK/notary.json" 2>/dev/null || echo "")"
	echo "notary status: $STATUS${ID:+ (submission $ID)}"
	if [ "$STATUS" = "Accepted" ]; then
		xcrun stapler staple "$APP"
		xcrun stapler validate "$APP"
		ditto -c -k --keepParent "$APP" "$ZIP"
		notarized=1
	else
		warn "NOT NOTARIZED: Apple returned \"$STATUS\". Details: xcrun notarytool log $ID --keychain-profile $PROFILE"
	fi
fi

echo "== Gatekeeper assessment"
spctl -a -vvv -t exec "$APP" 2>&1 || true
[ "$notarized" = 1 ] && echo "== signed, notarized and stapled: $ZIP" || echo "== signed but NOT notarized: $ZIP"
