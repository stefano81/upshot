#!/usr/bin/env bash
#
# Stamp pubspec.yaml's version for a release: the tag's name plus
# the commit count the tagged commit will have. Run it before the
# release commit — the stamp rides in that commit, so the count is
# HEAD's + 1, the number tool/version.sh derives from the tag
# afterwards (and the number the stores see). Re-stamping an
# already-tagged release reproduces that tag's own count.
#
#     tool/set_version.sh v0.0.3
#     git commit -am "chore(release): v0.0.3"
#     git tag v0.0.3
#     git push origin main v0.0.3
#
# Builds override pubspec at build time (--build-name/--build-number
# from tool/version.sh); this line is for local runs and source
# builders.

set -euo pipefail

tag=${1:?usage: tool/set_version.sh vX.Y.Z}
release_tag_re='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
if [[ ! "$tag" =~ $release_tag_re ]]; then
  echo "set_version.sh: release tag must be vX.Y.Z (got '$tag')" >&2
  exit 1
fi
name=${tag#v}

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  number=$(git rev-list --count "$tag")
else
  number=$(( $(git rev-list --count HEAD) + 1 ))
fi

# -i.bak works with both BSD (macOS) and GNU sed; drop the backup.
sed -i.bak -E "s/^version: .*/version: ${name}+${number}/" pubspec.yaml
rm -f pubspec.yaml.bak

echo "pubspec version: ${name}+${number}"