#!/usr/bin/env bash
#
# The app's build identity, from one source: the git tag and the
# commit graph. Source it:
#
#     source <(tool/version.sh)          # HEAD's identity
#     source <(tool/version.sh v0.0.2)   # a tag's identity
#
# It sets:
#
#   BUILD_NAME    the nearest tag, plus the commits past it for a
#                 dev build: 0.0.2 on the tag, 0.0.2+27 twenty-seven
#                 commits later (git-describe style; the +0 on the
#                 tag itself is omitted). The v prefix is stripped —
#                 it is not a valid version on either store.
#   BUILD_NUMBER  git rev-list --count — a monotonic integer, the
#                 shape Android's versionCode and iOS's
#                 CFBundleVersion require. Global, never reset.
#
# A tag argument names that release exactly (distance 0), which is
# what release.sh builds; HEAD's identity is for dev builds.

set -euo pipefail

release_tag_re='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'

ref=${1:-HEAD}
# A tag argument is a release identity; reject malformed ones before
# git can resolve them. HEAD may be a dev build, but its nearest tag
# must still be a valid release tag.
if [[ "$ref" == v* || "$ref" =~ ^[0-9] ]]; then
  if [[ ! "$ref" =~ $release_tag_re ]]; then
    echo "version.sh: release tag must be vX.Y.Z (got '$ref')" >&2
    exit 1
  fi
fi
tag=$(git describe --tags --abbrev=0 "$ref" 2>/dev/null) || {
  echo "version.sh: no tag reachable from $ref" >&2
  exit 1
}
if [[ ! "$tag" =~ $release_tag_re ]]; then
  echo "version.sh: nearest tag is not a vX.Y.Z release tag (got '$tag')" >&2
  exit 1
fi
distance=$(git rev-list --count "$tag".."$ref")
name=${tag#v}
if [ "$distance" -gt 0 ]; then name="$name+$distance"; fi

echo "BUILD_NAME=$name"
echo "BUILD_NUMBER=$(git rev-list --count "$ref")"