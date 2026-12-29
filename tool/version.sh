#!/usr/bin/env bash
#
# The app's build identity, from one source: the git tag and the
# commit graph. Source it:
#
#     source /dev/stdin <<<"$(tool/version.sh)"         # HEAD's identity
#     source /dev/stdin <<<"$(tool/version.sh v0.0.2)"  # a tag's identity
#
# It sets:
#
#   BUILD_NAME    the nearest tag to the selected ref, plus the
#                 commits from that tag to the ref: 0.0.2 on the tag,
#                 0.0.2+27 twenty-seven commits later. The v prefix is
#                 stripped — it is not a valid version on either
#                 store.
#   BUILD_NUMBER  git rev-list --count <ref> — a monotonic integer,
#                 the shape Android's versionCode and iOS's
#                 CFBundleVersion require. Global, never reset.
#
# No argument selects HEAD (a dev build). A tag argument names that
# release exactly (distance 0, the tag's own build number), which is
# what tool/release.sh builds when given that tag; a commit-ish selects
# that point.

set -euo pipefail

release_tag_re='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'

ref=${1:-HEAD}
# A tag argument is a release identity; reject malformed or missing
# tags before git can resolve them. Other refs (HEAD, branches,
# commit-ishes) select a point in the graph.
if [[ "$ref" == v* || "$ref" =~ ^[0-9] ]]; then
  if [[ ! "$ref" =~ $release_tag_re ]]; then
    echo "version.sh: release tag must be vX.Y.Z (got '$ref')" >&2
    exit 1
  fi
  if ! git rev-parse -q --verify "refs/tags/$ref" >/dev/null; then
    echo "version.sh: tag '$ref' does not exist" >&2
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