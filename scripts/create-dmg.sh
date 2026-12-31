#!/bin/bash
# Packages dist/export/Beringia.app as a signed, notarized, stapled disk image: dist/Beringia-<version>.dmg
# Usage: create-dmg.sh [--skip-notarize]    (an unnotarized image is refused by make-appcast.sh)
# Arranging the window needs permission to control Finder the first time.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NOTARIZE=1
case "${1:-}" in --skip-notarize) NOTARIZE=0 ;; "") ;; *) die "unknown argument '$1'" ;; esac

BACKGROUND="$REPO_ROOT/dmg/background.tiff"
MOUNTPOINT="/Volumes/$APP_NAME"
STAGING="$DIST/dmg-staging"; RW_DMG="$DIST/$APP_NAME-rw.dmg"; DEV=""

[ -d "$APP" ] || die "app not found; run build-release.sh first"
[ -f "$BACKGROUND" ] || die "background not found; run make-dmg-background.sh first"
[ "$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")" = "$VERSION" ] \
  || die "the exported app isn't version $VERSION; run build-release.sh again"
[ "$NOTARIZE" = 0 ] || [ -n "${NOTARY_PROFILE:-}" ] || die "NOTARY_PROFILE isn't set in release.config"
[ ! -e "$MOUNTPOINT" ] || die "$MOUNTPOINT is already mounted; eject it first"
# The hash, not the name: other certificates can share the name but lack a private key
SIGN_ID="$(security find-identity -v -p codesigning | awk -v t="($TEAM_ID)" '/Developer ID Application/ && index($0,t){print $2; exit}')"
[ -n "$SIGN_ID" ] || die "no usable Developer ID Application identity"

cleanup() { [ -z "$DEV" ] || hdiutil detach "$DEV" -force -quiet || true; rm -rf "$STAGING" "$RW_DMG"; }
trap cleanup EXIT
rm -rf "$STAGING" "$RW_DMG" "$DMG"; mkdir -p "$STAGING/.background"

echo "==> Building the disk image"
ditto "$APP" "$STAGING/$APP_NAME.app"
ln -s /Applications "$STAGING/Applications"
cp "$BACKGROUND" "$STAGING/.background/background.tiff"
hdiutil create -srcfolder "$STAGING" -volname "$APP_NAME" -fs HFS+ -format UDRW -ov "$RW_DMG" >/dev/null
DEV="$(hdiutil attach "$RW_DMG" -readwrite -noverify -noautoopen 2>/dev/null | awk '/\/Volumes\//{print $1; exit}')"
[ -n "$DEV" ] && [ -d "$MOUNTPOINT" ] || die "the disk image didn't mount at $MOUNTPOINT"
sleep "${DMG_SCAN_DELAY:-5}"   # let security scanners finish with the new volume

# Layout must match make-dmg-background.sh: 600x400 window, 128pt icons at (150,205) and (450,205)
osascript >/dev/null <<OSA
with timeout of 60 seconds
tell application "Finder"
  tell disk "$APP_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 800, 520}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 128
    set background picture of opts to file ".background:background.tiff"
    set position of item "$APP_NAME.app" of container window to {150, 205}
    set position of item "Applications" of container window to {450, 205}
    update without registering applications
    delay 1
    close
  end tell
end tell
end timeout
OSA
sync
hdiutil detach "$DEV" -quiet || hdiutil detach "$DEV" -force -quiet; DEV=""
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null

echo "==> Signing"
codesign --force --sign "$SIGN_ID" --timestamp "$DMG"
codesign --verify --strict "$DMG"
if [ "$NOTARIZE" = 0 ]; then echo "    $DMG (NOT notarized)"; exit 0; fi

echo "==> Notarizing (this can take a few minutes)"
result="$(xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait --output-format json)" || true
status="$(jq -r .status <<<"$result" 2>/dev/null || true)"; id="$(jq -r .id <<<"$result" 2>/dev/null || true)"
if [ "$status" != Accepted ]; then
  [ -z "$id" ] || xcrun notarytool log "$id" --keychain-profile "$NOTARY_PROFILE" >&2 || true
  die "notarization failed (status: ${status:-unknown})"
fi
xcrun stapler staple -q "$DMG"
xcrun stapler validate -q "$DMG" || die "the notarization ticket isn't stapled"
echo "    $DMG"
