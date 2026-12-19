#!/bin/sh
# Installs a built payload (mangodisk/build.sh, dsh/build.sh) as a rustyfiles add-on on this
# Mac, the way rustyfiles itself unpacks a download:
#   <dest>/<id>/addon.json, installed.json, <version>/<the payload>
# The payload's program is named <id>. rustyfiles starts it with --serve --theme <theme>
# --lang <code>; it prints the address of its page (http://127.0.0.1:<port>/...) on stdout
# and ends when its stdin closes.
# usage: make-addon.sh <payload folder> [dest]
set -eu

payload=${1%/}
dest=${2:-"$HOME/Library/Application Support/rustyfiles/addons"}
id=$(/usr/bin/plutil -extract id raw "$payload/addon.json")
version=$(/usr/bin/plutil -extract version raw "$payload/addon.json")

# The id and version become folder names.
case "$id$version" in *[!A-Za-z0-9._-]*) echo "bad id or version in $payload/addon.json" >&2; exit 1 ;; esac
[ -f "$payload/$id" ] && [ -x "$payload/$id" ] || { echo "$payload has no program named $id" >&2; exit 1; }

dir="$dest/$id"
rm -rf "$dir"
mkdir -p "$dir"
/usr/bin/ditto "$payload" "$dir/$version"
# a payload with a base beside it (dsh/build.sh): the base goes where rustyfiles keeps bases
if [ -d "$payload-base" ]; then
    /usr/bin/ditto "$payload-base" "$dir/base-local"
    ln -s ../base-local "$dir/$version/base"
fi
cp "$payload/addon.json" "$dir/addon.json"
printf '{"version":"%s","program":"%s"}\n' "$version" "$id" > "$dir/installed.json"
echo "$dir"
