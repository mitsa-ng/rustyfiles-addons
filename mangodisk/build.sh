#!/bin/sh
# Builds the MangoDisk add-on's payload: upstream MangoDisk at the version asked for, with
# serve mode (serve.patch) so its interface can be shown in a rustyfiles tab. Its own
# identifier keeps its settings and history apart from a MangoDisk installed beside it.
# usage: build.sh <add-on version, e.g. 3.0.1-r1>   (upstream version, then our revision)
# Prints the payload folder: the add-on's files for one version.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
version=${1:?usage: build.sh <version>}
case "$version" in *[!A-Za-z0-9._-]*) echo "bad version" >&2; exit 1 ;; esac
src="$here/../mangodisk-src"
if [ ! -d "$src" ]; then
    git -c core.autocrlf=false clone --depth 1 --branch "v${version%-r*}" https://github.com/harry0703/MangoDisk "$src"
    git -C "$src" apply "$here/serve.patch"
    # the one dependency serve mode adds; kept out of the patch so upstream's own changes
    # to its dependency list never make the patch fail
    (cd "$src/src-tauri" && cargo add tiny_http@0.12.0)
fi
cd "$src"
pnpm install --frozen-lockfile
# Windows only (the script does nothing elsewhere): the helper the build embeds
node scripts/build-privileged.mjs --release
# upstream's build:frontend also enforces chunk size budgets that drift by toolchain
pnpm tauri build --no-bundle --config '{"build":{"beforeBuildCommand":"pnpm exec vite build"},"identifier":"app.mangodisk.rustyfiles"}'
case "$(uname -s)" in MINGW* | MSYS* | CYGWIN*) exe=.exe ;; *) exe= ;; esac
out="$here/payload"
rm -rf "$out"
mkdir -p "$out"
cp "target/release/MangoDisk$exe" "$out/mangodisk$exe"
sed "s/\"version\": *\"[^\"]*\"/\"version\": \"$version\"/" "$here/addon.json" > "$out/addon.json"
echo "$out"
