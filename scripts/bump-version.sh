#!/bin/bash
# Raises the version in Project.swift. The build number always goes up by one: Sparkle compares it.
# Usage: bump-version.sh major|minor|patch|build|X.Y.Z
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
IFS=. read -r a b c <<<"$VERSION"
case "${1:-}" in
  major) new="$((a+1)).0.0" ;; minor) new="$a.$((b+1)).0" ;; patch) new="$a.$b.$((c+1))" ;; build) new="$VERSION" ;;
  *) [[ "${1:-}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: bump-version.sh major|minor|patch|build|X.Y.Z"; new="$1" ;;
esac
sed -i '' -e "s/^    \"MARKETING_VERSION\": .*/    \"MARKETING_VERSION\": \"$new\",/" \
  -e "s/^    \"CURRENT_PROJECT_VERSION\": .*/    \"CURRENT_PROJECT_VERSION\": \"$((BUILD+1))\",/" "$REPO_ROOT/Project.swift"
echo "$VERSION ($BUILD) -> $new ($((BUILD+1)))"
