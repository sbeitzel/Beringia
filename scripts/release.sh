#!/bin/bash
# Makes a complete release, ready to upload: checks, tests, build, disk image, notarization, appcast.
# Before running it: bump-version.sh, write release-notes/Beringia-<version>.html, commit, tag v<version>, push both.
# Nothing is uploaded. The last step lists the files to upload.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

[ "$REHEARSAL" != 1 ] || die "rehearsals run the individual scripts"
[ -z "$(git status --porcelain)" ] || die "there are uncommitted changes"
TAG="v$VERSION"
[ "$(git rev-parse -q --verify "refs/tags/$TAG^{commit}")" = "$(git rev-parse HEAD)" ] || die "HEAD isn't tagged $TAG"
# The GPL requires the matching source to be available
[ -n "$(git ls-remote --tags origin "$TAG")" ] || die "$TAG isn't pushed to origin"
[ -f "release-notes/$APP_NAME-$VERSION.html" ] || die "release-notes/$APP_NAME-$VERSION.html not found"
old_icon=ae6702500b1a87f088fda6b9b7f2076bf977546d98fdfe589465474f5da5b46d
[ "$(shasum -a 256 Mastonaut/Application/Mastonaut.icns | cut -d' ' -f1)" != "$old_icon" ] \
  || die "the app still has Mastonaut's icon; Beringia needs its own before release"

echo "==> Testing"
xcodegen --quiet
mkdir -p "$DIST"
xcodebuild -project Mastonaut.xcodeproj -scheme Mastonaut -destination 'platform=macOS,arch=arm64' test > "$DIST/test.log" 2>&1 \
  || die "tests failed; see $DIST/test.log"

scripts/build-release.sh
scripts/create-dmg.sh
scripts/make-appcast.sh

cat <<EOF
==> On the website's Beringia page, set the download link to /dist/Beringia/$APP_NAME-$VERSION.dmg
    and the source link to https://github.com/sbeitzel/Beringia/tree/$TAG, then rebuild the site and upload both.
EOF
