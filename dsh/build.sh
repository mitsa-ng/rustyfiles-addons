#!/bin/sh
# Builds the DSH add-on's payload: an official Node.js and the dsh package from npm, with
# the launcher beside them, so the add-on needs nothing installed where it runs.
# usage: build.sh <add-on version, e.g. 0.3.0-rc.4-r1>   (dsh's version, then our revision)
# Leaves two folders: payload (dsh itself, new with every dsh version) and payload-base (Node.js
# and the libraries dsh uses, which change rarely). rustyfiles keeps a base between versions, so
# an update fetches only the first. payload-base.id names the base by what is in it.
# Prints the payload folder.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
version=${1:?usage: build.sh <version>}
case "$version" in *[!A-Za-z0-9._-]*) echo "bad version" >&2; exit 1 ;; esac
# dsh asks for Node ^24.22.3 || >=26.13.1; this is the 24 LTS line.
NODE=v24.24.0
case "$(uname -s)" in Darwin) os=darwin ;; Linux) os=linux ;; MINGW* | MSYS* | CYGWIN*) os=win ;; *) echo "unsupported system" >&2; exit 1 ;; esac
case "$(uname -m)" in arm64 | aarch64) arch=arm64 ;; x86_64) arch=x64 ;; *) echo "unsupported machine" >&2; exit 1 ;; esac

cache="$here/.cache"
out="$here/payload"
name="node-$NODE-$os-$arch"
# Windows: a zip with node.exe at its top; elsewhere a tarball with bin/node
if [ "$os" = win ]; then archive="$name.zip"; else archive="$name.tar.xz"; fi
mkdir -p "$cache"
[ -f "$cache/$archive" ] || curl -fsSL "https://nodejs.org/dist/$NODE/$archive" -o "$cache/$archive"
curl -fsSL "https://nodejs.org/dist/$NODE/SHASUMS256.txt" -o "$cache/SHASUMS256.txt"
want=$(awk -v f="$archive" '$2 == f { print $1 }' "$cache/SHASUMS256.txt")
# (Git for Windows has sha256sum and no shasum; a Mac the other way round)
if command -v sha256sum >/dev/null; then have=$(sha256sum "$cache/$archive"); else have=$(shasum -a 256 "$cache/$archive"); fi
have=${have%% *}
[ -n "$want" ] && [ "$want" = "$have" ] || { echo "Node.js download does not match its checksum" >&2; exit 1; }
rm -rf "$cache/$name"
if [ "$os" = win ]; then
    # (the Windows runner's shell has no unzip; 7-Zip is what scripts/release.sh packs with too)
    7z x "$cache/$archive" -o"$cache" >/dev/null
    node="$cache/$name/node.exe"
    npm() { PATH="$cache/$name:$PATH" "$node" "$cache/$name/node_modules/npm/bin/npm-cli.js" "$@"; }
else
    tar -xJf "$cache/$archive" -C "$cache"
    node="$cache/$name/bin/node"
    npm() { PATH="$cache/$name/bin:/usr/bin:/bin" "$cache/$name/bin/npm" "$@"; }
fi

base="$here/payload-base"
rm -rf "$out" "$base"
mkdir -p "$out/app" "$base/node/bin" "$base/node_modules/@deepseek-ai"
# npm builds the payload and stays behind: the add-on runs node alone
if [ "$os" = win ]; then cp "$node" "$base/node/node.exe"; else cp "$node" "$base/node/bin/node"; fi
cp "$cache/$name/LICENSE" "$base/node/LICENSE"
# no settings of this machine's user: the result must not depend on them
npm_config_userconfig=/dev/null npm install --prefix "$out/app" --no-audit --no-fund --omit=dev "@deepseek-ai/dsh@${version%-r*}"
"$node" "$out/app/node_modules/@deepseek-ai/dsh/lib/bin.js" --version >/dev/null \
    || { echo "the dsh from npm does not start" >&2; exit 1; }
# The base: every library that is not dsh's own, and dsh's two packages of native programs.
# dsh's own packages look for them one folder up, through the node_modules link.
modules="$out/app/node_modules"
"$node" -e '
const { createHash } = require("node:crypto");
const lock = require(process.argv[1] + "/.package-lock.json");
const own = /^node_modules\/@deepseek-ai\/(?![^/]*-(darwin|linux|win32)-(arm64|x64)(-[a-z0-9]+)?(\/|$))/;
const kept = Object.entries(lock.packages).filter(([path]) => !own.test(path)).map(([path, p]) => `${path}@${p.version} ${p.integrity || ""}`).sort();
process.stdout.write(createHash("sha256").update(process.argv[2] + "\n" + kept.join("\n")).digest("hex").slice(0, 12));
' "$modules" "$name" > "$here/payload-base.id"
for entry in "$modules"/* "$modules"/.[!.]*; do
    [ -e "$entry" ] || continue
    [ "$(basename "$entry")" = "@deepseek-ai" ] || mv "$entry" "$base/node_modules/"
done
for entry in "$modules/@deepseek-ai"/*; do
    # only the packages that are nothing but a native program for one system: one that
    # imports dsh's own packages would not find them from the base
    case "$(basename "$entry")" in *-darwin-arm64 | *-darwin-x64 | *-linux-arm64 | *-linux-x64 | *-linux-arm64-* | *-linux-x64-* | *-win32-arm64 | *-win32-x64)
        mv "$entry" "$base/node_modules/@deepseek-ai/" ;;
    esac
done
if [ "$os" = win ]; then
    # rustyfiles starts <id>.exe on Windows; it makes the node_modules link itself, as a junction
    cargo build --release --manifest-path "$here/launcher/Cargo.toml"
    cp "$here/launcher/target/release/dsh.exe" "$out/dsh.exe"
else
    ln -s base/node_modules "$out/node_modules"
    cp "$here/dsh" "$out/dsh"
    chmod +x "$out/dsh"
fi
# the host's colours for dsh's page (rustyfiles puts a tab.css it finds here into the page)
cp "$here/tab.css" "$out/tab.css"
sed "s/\"version\": *\"[^\"]*\"/\"version\": \"$version\"/" "$here/addon.json" > "$out/addon.json"
echo "$out"
