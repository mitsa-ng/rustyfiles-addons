#!/bin/sh
# Zips a built payload and attaches it to the add-on's release, made if it is not there yet.
# usage: release.sh <id> <version> <payload folder>   (needs gh and GH_TOKEN)
set -eu
id=$1 version=$2 payload=$3
case "$(uname -s)-$(uname -m)" in
Darwin-arm64) platform=macos-arm64 ;;
Darwin-x86_64) platform=macos-x64 ;;
Linux-x86_64) platform=linux-x64 ;;
Linux-aarch64) platform=linux-arm64 ;;
MINGW*-x86_64 | MSYS*-x86_64) platform=x64 ;;
*) echo "no platform name for $(uname -s)-$(uname -m)" >&2; exit 1 ;;
esac
zip="$PWD/$id-$version-$platform.zip"
rm -f "$zip"
case "$platform" in
macos-*) /usr/bin/ditto -c -k "$payload" "$zip" ;;
linux-*) (cd "$payload" && zip -qry "$zip" .) ;;
*) (cd "$payload" && 7z a -tzip "$zip" . >/dev/null) ;;
esac
tag="$id-$version"
# the builds for the other platforms make the same release at the same moment
for attempt in 1 2 3 4 5; do
    gh release view "$tag" >/dev/null 2>&1 && break
    gh release create "$tag" --title "$id $version" --notes "Built from upstream by .github/workflows/update.yml." && break
    sleep 5
done
gh release upload "$tag" "$zip" --clobber
# the source of a build that changes upstream's goes with it (MangoDisk is GPL-3.0-only)
source="$id-$version-source.tar.gz"
if [ -f "$source" ] && [ "$platform" = macos-arm64 ]; then gh release upload "$tag" "$source" --clobber; fi
echo "$zip"
