#!/bin/sh
# Makes the folder of add-ons Mangrove comes with, laid out as its add-ons root: DSH and MangoDisk
# as addons.json lists them for <platform>, each download checked against the listed SHA-256. The
# built-in copy is the listed one, so the app's own update check never swaps it for another version.
# The host's build copies the folder into the app.
#   usage: builtin.sh <platform: macos-arm64 | linux-x64 | x64> <out folder>     (needs node, curl)
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
platform=${1:?usage: builtin.sh <platform> <out>} out=${2:?usage: builtin.sh <platform> <out>}
rm -rf "$out"
mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
win() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else printf '%s' "$1"; fi; }
for id in dsh mangodisk; do
    set -- $(node -e '
const a = require(process.argv[1]).addons.find(a => a.id === process.argv[2]), f = a && a.files && a.files[process.argv[3]];
if (!f || f.base) { console.error("addons.json lists no plain " + process.argv[2] + " download for " + process.argv[3]); process.exit(1); }
console.log(f.url, f.sha256);
' "$repo/addons.json" "$id" "$platform")
    url=$1 want=$2
    case "$url" in https://github.com/mitsa-ng/rustyfiles-addons/releases/download/*) ;; *) echo "unexpected download: $url" >&2; exit 1 ;; esac
    curl -fsSL --retry 3 "$url" -o "$work/$id.zip"
    if command -v sha256sum >/dev/null; then have=$(sha256sum "$work/$id.zip"); else have=$(shasum -a 256 "$work/$id.zip"); fi
    [ "${have%% *}" = "$want" ] || { echo "$id's download does not match its SHA-256" >&2; exit 1; }
    mkdir "$work/$id"
    case "$platform" in
    macos-*) /usr/bin/ditto -x -k "$work/$id.zip" "$work/$id" ;;
    linux-*) unzip -q "$work/$id.zip" -d "$work/$id" ;;
    *) 7z x "$(win "$work/$id.zip")" -o"$(win "$work/$id")" >/dev/null ;;
    esac
    sh "$repo/make-addon.sh" "$work/$id" "$out" >/dev/null
done
ls "$out"
