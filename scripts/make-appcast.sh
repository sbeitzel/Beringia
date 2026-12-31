#!/bin/bash
# Adds dist/Beringia-<version>.dmg to UPDATES_DIR, then writes the signed appcast and delta updates there.
# UPDATES_DIR is the local copy of the website's /dist/Beringia/. The Sparkle key is read from 1Password
# through a pipe and never written to disk; `op` must be able to ask you to sign in.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ -n "$UPDATES_DIR" ] || die "UPDATES_DIR isn't set in release.config"
[ -f "$DMG" ] || die "$DMG not found; run create-dmg.sh first"
if ! xcrun stapler validate -q "$DMG" >/dev/null 2>&1; then
  [ "$REHEARSAL" = 1 ] || die "$DMG isn't notarized. macOS would block it on other Macs, so it can't be published."
  echo "note: this rehearsal image isn't notarized"
fi
NOTES="$REPO_ROOT/release-notes/$APP_NAME-$VERSION.html"
[ -f "$NOTES" ] || [ "$REHEARSAL" = 1 ] || die "release notes not found: $NOTES"
GEN="$DIST/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast"
[ -x "$GEN" ] || die "generate_appcast not found; run build-release.sh first"
FEED="$(plutil -extract SUFeedURL raw -o - "$APP/Contents/Info.plist")"
PREFIX="${FEED%/*}/"

mkdir -p "$UPDATES_DIR"
existing="$UPDATES_DIR/$(basename "$DMG")"
if [ -f "$existing" ] && ! cmp -s "$DMG" "$existing"; then
  [ "$REHEARSAL" = 1 ] || die "$existing already exists and differs. Never replace a published version: bump the version instead, or delete that file if it was never uploaded."
fi
sign() {
  if [ -n "${ED_KEY_FILE:-}" ]; then "$@" < "$ED_KEY_FILE"; return; fi
  command -v op >/dev/null || die "1Password's op not found"
  op whoami >/dev/null 2>&1 || eval "$(op signin)"
  local key; key="$(op read "$SPARKLE_KEY_REF")" || die "couldn't read the Sparkle key from 1Password"
  printf '%s\n' "$key" | "$@"
}
[ -n "${ED_KEY_FILE:-}" ] || [ -n "${SPARKLE_KEY_REF:-}" ] || die "SPARKLE_KEY_REF isn't set in release.config"

cp "$DMG" "$UPDATES_DIR/"
[ ! -f "$NOTES" ] || cp "$NOTES" "$UPDATES_DIR/"
echo "==> Writing the appcast"
sign "$GEN" --ed-key-file - --download-url-prefix "$PREFIX" \
  --link "https://www.coprosperitysphere.com/apps/Beringia" -o "$UPDATES_DIR/${FEED##*/}" "$UPDATES_DIR"

grep -q "<sparkle:shortVersionString>$VERSION<" "$UPDATES_DIR/${FEED##*/}" || die "the appcast doesn't list $VERSION"
echo "==> Upload the contents of $UPDATES_DIR (except old_updates) to $PREFIX, appcast.xml last:"
( cd "$UPDATES_DIR" && find . -maxdepth 1 -type f ! -name '.*' | sed 's|^\./|    |' | sort )
