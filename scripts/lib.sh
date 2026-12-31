# shellcheck shell=bash disable=SC2034
# Shared settings for the release scripts. Source this; don't run it.
#
# Machine-specific values come from release.config in the repo root (git-ignored;
# see release.config.example). Environment variables of the same name win.
#
# Rehearsals: set REHEARSAL=1 plus any of VERSION, BUILD, FEED_URL, PUBLIC_KEY,
# ED_KEY_FILE, UPDATES_DIR and DIST to make test builds that update from a test feed.

set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Beringia"
TEAM_ID="D3DPVGA48J"
REHEARSAL="${REHEARSAL:-0}"

if [ -f "$REPO_ROOT/release.config" ]; then
  while IFS='=' read -r key value; do
    case "$key" in
      NOTARY_PROFILE|SPARKLE_KEY_REF|UPDATES_DIR) [ -n "${!key:-}" ] || printf -v "$key" '%s' "$value" ;;
      ''|\#*) ;;
      *) die "unknown setting '$key' in release.config" ;;
    esac
  done < "$REPO_ROOT/release.config"
fi
UPDATES_DIR="${UPDATES_DIR:-}"; UPDATES_DIR="${UPDATES_DIR/#\~/$HOME}"

project_setting() { sed -n "s/^    \"$1\": \"\(.*\)\",\$/\1/p" "$REPO_ROOT/Project.swift" | head -1; }

# Resolves the packages and generates Mastonaut.xcworkspace.
generate_project() {
  command -v tuist >/dev/null || die "tuist not found (run 'mise install')"
  mkdir -p "$DIST"
  ( cd "$REPO_ROOT" && tuist install && tuist generate --no-open ) > "$DIST/generate.log" 2>&1 \
    || die "tuist failed; see $DIST/generate.log"
}

if [ "$REHEARSAL" != 1 ]; then
  for v in VERSION BUILD FEED_URL PUBLIC_KEY ED_KEY_FILE; do
    [ -z "${!v:-}" ] || die "$v can only be overridden with REHEARSAL=1"
  done
fi
VERSION="${VERSION:-$(project_setting MARKETING_VERSION)}"
BUILD="${BUILD:-$(project_setting CURRENT_PROJECT_VERSION)}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "bad version '$VERSION' (expected X.Y.Z)"
[[ "$BUILD" =~ ^[0-9]+$ ]] || die "bad build number '$BUILD'"

DIST="${DIST:-$REPO_ROOT/dist}"
APP="$DIST/export/$APP_NAME.app"
DMG="$DIST/$APP_NAME-$VERSION.dmg"
