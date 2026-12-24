#!/bin/sh
# Builds the DSH add-on's payload: the launcher (dsh, a sh script; dsh.exe on Windows) and the
# host's colours for dsh's page. dsh itself is the user's own (see the launcher): nothing of it
# is bundled, so the add-on's version is this folder's revision, not dsh's.
# usage: build.sh <add-on version, e.g. user-r8>      Prints the payload folder.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
version=${1:?usage: build.sh <version>}
case "$version" in *[!A-Za-z0-9._-]*) echo "bad version" >&2; exit 1 ;; esac
out="$here/payload"
rm -rf "$out" "$here/payload-base" "$here/payload-base.id"
mkdir -p "$out"
case "$(uname -s)" in
MINGW* | MSYS* | CYGWIN*)
    # Mangrove and rustyfiles start <id>.exe on Windows
    cargo build --release --manifest-path "$here/launcher/Cargo.toml"
    cp "$here/launcher/target/release/dsh.exe" "$out/dsh.exe"
    ;;
*)
    cp "$here/dsh" "$out/dsh"
    chmod +x "$out/dsh"
    ;;
esac
# the host's colours for dsh's page (the host puts a tab.css it finds here into the page)
cp "$here/tab.css" "$out/tab.css"
sed "s/\"version\": *\"[^\"]*\"/\"version\": \"$version\"/" "$here/addon.json" > "$out/addon.json"
echo "$out"
