#!/bin/sh
# Builds the DSH add-on's payload: an official Node.js and the dsh package from npm, with
# the launcher beside them, so the add-on needs nothing installed where it runs.
# usage: build.sh <add-on version, e.g. 0.3.0-rc.4-r1>   (dsh's version, then our revision)
# Prints the payload folder: the add-on's files for one version.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
version=${1:?usage: build.sh <version>}
case "$version" in *[!A-Za-z0-9._-]*) echo "bad version" >&2; exit 1 ;; esac
# dsh asks for Node ^24.22.3 || >=26.13.1; this is the 24 LTS line.
NODE=v24.24.0
case "$(uname -s)" in Darwin) os=darwin ;; Linux) os=linux ;; *) echo "unsupported system" >&2; exit 1 ;; esac
case "$(uname -m)" in arm64 | aarch64) arch=arm64 ;; x86_64) arch=x64 ;; *) echo "unsupported machine" >&2; exit 1 ;; esac

cache="$here/.cache"
out="$here/payload"
name="node-$NODE-$os-$arch"
mkdir -p "$cache"
[ -f "$cache/$name.tar.xz" ] || curl -fsSL "https://nodejs.org/dist/$NODE/$name.tar.xz" -o "$cache/$name.tar.xz"
curl -fsSL "https://nodejs.org/dist/$NODE/SHASUMS256.txt" -o "$cache/SHASUMS256.txt"
want=$(awk -v f="$name.tar.xz" '$2 == f { print $1 }' "$cache/SHASUMS256.txt")
have=$(shasum -a 256 "$cache/$name.tar.xz" | awk '{ print $1 }')
[ -n "$want" ] && [ "$want" = "$have" ] || { echo "Node.js download does not match its checksum" >&2; exit 1; }
rm -rf "$cache/$name"
tar -xJf "$cache/$name.tar.xz" -C "$cache"

rm -rf "$out"
mkdir -p "$out/node/bin" "$out/app"
# npm builds the payload and stays behind: the add-on runs node alone
cp "$cache/$name/bin/node" "$out/node/bin/node"
cp "$cache/$name/LICENSE" "$out/node/LICENSE"
# no settings of this machine's user: the result must not depend on them
PATH="$cache/$name/bin:/usr/bin:/bin" npm_config_userconfig=/dev/null \
    "$cache/$name/bin/npm" install --prefix "$out/app" --no-audit --no-fund --omit=dev "@deepseek-ai/dsh@${version%-r*}"
cp "$here/dsh" "$out/dsh"
chmod +x "$out/dsh"
# the host's colours for dsh's page (rustyfiles puts a tab.css it finds here into the page)
cp "$here/tab.css" "$out/tab.css"
sed "s/\"version\": *\"[^\"]*\"/\"version\": \"$version\"/" "$here/addon.json" > "$out/addon.json"
"$out/node/bin/node" "$out/app/node_modules/@deepseek-ai/dsh/lib/bin.js" --version >/dev/null \
    || { echo "the bundled dsh does not start" >&2; exit 1; }
echo "$out"
