#!/bin/sh
# Zips a built payload and attaches it to the add-on's release, made if it is not there yet.
# A payload that sits on a base (dsh/build.sh) gets its base released once, under the name
# of what is in it, and a note beside the zip saying where that base is.
# usage: release.sh <id> <version> <payload folder> [base folder]   (needs gh and GH_TOKEN)
set -eu
id=$1 version=$2 payload=$3 base=${4:-}
case "$(uname -s)-$(uname -m)" in
Darwin-arm64) platform=macos-arm64 ;;
Darwin-x86_64) platform=macos-x64 ;;
Linux-x86_64) platform=linux-x64 ;;
Linux-aarch64) platform=linux-arm64 ;;
MINGW*-x86_64 | MSYS*-x86_64) platform=x64 ;;
*) echo "no platform name for $(uname -s)-$(uname -m)" >&2; exit 1 ;;
esac
pack() { # <folder> <zip>
    rm -f "$2"
    case "$platform" in
    macos-*) /usr/bin/ditto -c -k "$1" "$2" ;;
    linux-*) (cd "$1" && zip -qry "$2" .) ;;
    *) (cd "$1" && 7z a -tzip "$2" . >/dev/null) ;;
    esac
}
release() { # <tag> <title>: the builds for the other platforms make it at the same moment
    for attempt in 1 2 3 4 5; do
        gh release view "$1" >/dev/null 2>&1 && return
        gh release create "$1" --title "$2" --latest=false --notes "Built from upstream by .github/workflows/update.yml." && return
        sleep 5
    done
    return 1
}
zip="$PWD/$id-$version-$platform.zip"
pack "$payload" "$zip"
tag="$id-$version"
release "$tag" "$id $version"
gh release upload "$tag" "$zip" --clobber
if [ -n "$base" ]; then
    base_id=$(cat "$base.id")
    case "$base_id" in *[!a-f0-9]* | "") echo "bad base id" >&2; exit 1 ;; esac
    base_tag="$id-base-$base_id"
    base_zip="$id-base-$base_id-$platform.zip"
    note="$PWD/$id-$version-$platform.base.json"
    rm -f "$note"
    # released already (the usual case): its note says where it is and what its hash is
    if ! gh release download "$base_tag" --pattern "$base_zip.json" --output "$note" 2>/dev/null; then
        pack "$base" "$PWD/$base_zip"
        if command -v sha256sum >/dev/null; then sum=$(sha256sum "$PWD/$base_zip"); else sum=$(shasum -a 256 "$PWD/$base_zip"); fi
        printf '{"url":"https://github.com/%s/releases/download/%s/%s","sha256":"%s","size":%s}\n' \
            "$GITHUB_REPOSITORY" "$base_tag" "$base_zip" "${sum%% *}" "$(wc -c < "$PWD/$base_zip" | tr -d ' ')" > "$note"
        cp "$note" "$PWD/$base_zip.json"
        release "$base_tag" "$id base $base_id"
        # the zip before its note: a note is the sign that its zip is there
        gh release upload "$base_tag" "$PWD/$base_zip" --clobber
        gh release upload "$base_tag" "$PWD/$base_zip.json" --clobber
    fi
    gh release upload "$tag" "$note" --clobber
fi
# the source of a build that changes upstream's goes with it (MangoDisk is GPL-3.0-only)
source="$id-$version-source.tar.gz"
if [ -f "$source" ] && [ "$platform" = macos-arm64 ]; then gh release upload "$tag" "$source" --clobber; fi
echo "$zip"
