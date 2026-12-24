#!/bin/sh
# Lays a built payload (mangodisk/build.sh, dsh/build.sh) out as an installed add-on, the way
# Mangrove and rustyfiles unpack a download:
#   <dest>/<id>/addon.json, installed.json, <version>/<the payload>
# The payload's program is named <id> (<id>.exe on Windows). The host starts it with --serve
# --theme <theme> --lang <code>; it prints the address of its page (http://127.0.0.1:<port>/...)
# on stdout and ends when its stdin closes. Also makes the add-ons Mangrove comes with.
# usage: make-addon.sh <payload folder> [dest]
set -eu

payload=${1%/}
dest=${2:-"$HOME/Library/Application Support/rustyfiles/addons"}
field() { sed -n "s/^ *\"$1\": *\"\\([^\"]*\\)\".*/\\1/p" "$payload/addon.json" | head -1; }
id=$(field id)
version=$(field version)

# The id and version become folder names.
case "$id$version" in "" | *[!A-Za-z0-9._-]*) echo "bad id or version in $payload/addon.json" >&2; exit 1 ;; esac
if [ -f "$payload/$id.exe" ]; then program="$id.exe"; else program=$id; fi
[ -f "$payload/$program" ] || { echo "$payload has no program named $id" >&2; exit 1; }

dir="$dest/$id"
rm -rf "$dir"
mkdir -p "$dir"
cp -R "$payload" "$dir/$version"
# a payload with a base beside it: the base goes where the host keeps bases
if [ -d "$payload-base" ]; then
    cp -R "$payload-base" "$dir/base-local"
    ln -s ../base-local "$dir/$version/base"
fi
cp "$payload/addon.json" "$dir/addon.json"
# (the Mac host reads "program", the Windows and Linux one "exe")
printf '{"version":"%s","program":"%s","exe":"%s"}\n' "$version" "$program" "$program" > "$dir/installed.json"
echo "$dir"
