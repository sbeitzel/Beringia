#!/bin/bash
# Archives the Release build and exports it signed with Developer ID, to dist/export/Beringia.app.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

command -v xcodegen >/dev/null || die "xcodegen not found (brew install xcodegen)"
[ -f /opt/homebrew/opt/chruby/share/chruby/chruby.sh ] || die "chruby not found; the help book needs it (brew install chruby)"
[ -d "$HOME/.rubies/ruby-3.1.3" ] || [ -d /opt/rubies/ruby-3.1.3 ] || die "ruby-3.1.3 not found; the help book needs it"
security find-identity -v -p codesigning | grep -q "Developer ID Application: .*($TEAM_ID)" \
  || die "no usable Developer ID Application identity for $TEAM_ID (certificate and private key) in the keychain"

ARCHIVE="$DIST/$APP_NAME.xcarchive"
rm -rf "$ARCHIVE" "$DIST/export"; mkdir -p "$DIST"

settings=(MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD")
[ -z "${FEED_URL:-}" ]   || settings+=(SPARKLE_FEED_URL="$FEED_URL")
[ -z "${PUBLIC_KEY:-}" ] || settings+=(SPARKLE_PUBLIC_KEY="$PUBLIC_KEY")

echo "==> Building $APP_NAME $VERSION ($BUILD)"
( cd "$REPO_ROOT" && xcodegen --quiet )
xcodebuild -project "$REPO_ROOT/Mastonaut.xcodeproj" -scheme "Mastonaut Release" -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath "$DIST/DerivedData" -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates archive "${settings[@]}" > "$DIST/archive.log" 2>&1 \
  || { grep -E 'error:' "$DIST/archive.log" | sort -u | head -20 >&2; die "archive failed; see $DIST/archive.log"; }

echo "==> Exporting with Developer ID"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$DIST/export" \
  -exportOptionsPlist "$REPO_ROOT/scripts/ExportOptions.plist" -allowProvisioningUpdates > "$DIST/export.log" 2>&1 \
  || { grep -E 'error:' "$DIST/export.log" | sort -u | head -20 >&2; die "export failed; see $DIST/export.log"; }

echo "==> Checking the exported app"
info() { plutil -extract "$1" raw -o - "$APP/Contents/Info.plist"; }
[ "$(info CFBundleShortVersionString)" = "$VERSION" ] || die "exported app has the wrong version"
[ "$(info CFBundleVersion)" = "$BUILD" ] || die "exported app has the wrong build number"
[ "$(info CFBundleIdentifier)" = com.qbcps.beringia.mac ] || die "wrong bundle ID: $(info CFBundleIdentifier)"
codesign --verify --deep --strict "$APP" || die "signature check failed"
for code in "$APP" "$APP"/Contents/PlugIns/*.appex "$APP"/Contents/Frameworks/*.framework; do
  sig="$(codesign -dvv "$code" 2>&1)"
  grep -q "^Authority=Developer ID Application: .*($TEAM_ID)" <<<"$sig" || die "not signed with Developer ID: $code"
  grep -q "^Timestamp=" <<<"$sig" || die "no secure timestamp: $code"
  grep -q "flags=.*runtime" <<<"$sig" || die "hardened runtime is off: $code"
  ! codesign -d --entitlements - --xml "$code" 2>/dev/null | grep -q get-task-allow || die "debug entitlement present: $code"
done
echo "    $APP"
