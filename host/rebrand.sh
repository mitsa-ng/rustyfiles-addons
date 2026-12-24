#!/bin/sh
# Makes Mangrove from a rustyfiles tree (with this repo's add-on patch applied): copies the tree, renames
# it there and syncs the result into the build tree, so the source keeps rustyfiles' names and upstream's
# changes still apply to it. Files whose text did not change keep their times: builds stay incremental.
#   usage: rebrand.sh <rustyfiles tree> <build tree>
# The name in prose ("rustyfiles is free") becomes "Mangrove"; in paths, ids and file names "mangrove".
# Upstream's raw files (themes, its add-on list) and rustyfiles.com stay theirs; links to the project
# (repo, issues, releases, updates) go to this repo. rustyfiles' MIT licence and notices stay as they are.
set -eu
src=$(cd "${1:?usage: rebrand.sh <rustyfiles tree> <build tree>}" && pwd)
dst=${2:?usage: rebrand.sh <rustyfiles tree> <build tree>}
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$dst"
dst=$(cd "$dst" && pwd)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
# (tar and cmp, no rsync: Windows' Git Bash has none, and the Mac's openrsync skipped changed files with --checksum)
(cd "$src" && tar -cf - --exclude=.git --exclude=./target --exclude=./macos/build --exclude=./macos/.build --exclude=node_modules .) | (cd "$stage" && tar -xf -)
cd "$stage"

# files and folders named after it, deepest first
find . -depth -name '*[Rr]usty[Ff]iles*' ! -path './vendor/*' | while IFS= read -r p; do
    mv "$p" "$(dirname "$p")/$(basename "$p" | sed 's/RustyFiles/Mangrove/g; s/rustyfiles/mangrove/g')"
done

# the text (README, docs, licences, upstream's CI and its own lists are left alone: they are not shipped)
grep -rlI -i rustyfiles . \
    --exclude-dir=.github --exclude-dir=.signpath --exclude-dir=docs --exclude-dir=notes --exclude-dir=vendor \
    --exclude='README*' --exclude='LICENSE*' --exclude=SECURITY.md --exclude=themes.json --exclude=addons.json \
    | while IFS= read -r f; do perl -CSD -Mutf8 -pi -e '
        s{https://github\.com/gelenmedya/rustyfiles(?![\w.-])}{https://github.com/mitsa-ng/rustyfiles-addons}g;
        s{gelenmedya/rustyfiles}{\x{1}A}g;
        s{rustyfiles\.com}{\x{1}B}g;
        s{gelenmedya\.rustyfiles_}{\x{1}C}g;
        s{mitsa-ng/rustyfiles-addons}{\x{1}D}g;
        s{RUSTYFILES}{MANGROVE}g;
        s{RustyFiles|Rustyfiles}{Mangrove}g;
        s{(?<![\w./\\:-])rustyfiles(?=[\x27\x{2019},;!?)\]]|\s|\.(?:\s|$|["\x27<])|:\s|$|\p{Ll})}{Mangrove}g;
        s{rustyfiles}{mangrove}g;
        s{\x{1}A}{gelenmedya/rustyfiles}g;
        s{\x{1}B}{rustyfiles.com}g;
        s{\x{1}C}{gelenmedya.rustyfiles_}g;
        s{\x{1}D}{mitsa-ng/rustyfiles-addons}g;
    ' "$f"; done

# what the rules above cannot tell: ids, and a bare name that is shown, not used as a path
perl -0pi -e 's{com\.mangrove\.mac}{io.github.mitsa-ng.mangrove}g; s{(<key>CFBundle(?:Display)?Name</key>\s*<string>)mangrove<}{$1Mangrove<}g' macos/Info.plist
perl -pi -e 's{com\.mangrove\.linux}{io.github.mitsa-ng.mangrove}g' crates/rf-app/src/linux_stubs.rs
# upstream's "Local\rustyfiles" starts with the escape \r; \m is none, so the backslash is written as one
perl -pi -e 's{"Local\\mangrove-test-event}{"Local\\\\mangrove-test-event}' crates/rf-win/src/taskbar_hide.rs
perl -pi -e 's{macos/build/mangrove\.app}{macos/build/Mangrove.app}g' macos/build.sh
perl -pi -e 's{NSMenu\(title: "mangrove"\)}{NSMenu(title: "Mangrove")}' macos/Sources/Mangrove/MainMenu.swift
perl -pi -e 's{tooltip: "mangrove"\.into\(\)}{tooltip: "Mangrove".into()}' crates/rf-app/src/background.rs
perl -pi -e 's{"mangrove", true\)}{"Mangrove", true)}g; s{=> "mangrove",}{=> "Mangrove",}' crates/rf-app/src/addons_page.rs crates/rf-app/src/bench_view.rs
# upstream's own add-on list still says who made its add-ons: rustyfiles
perl -pi -e 's{a\.by\.as_deref\(\) == Some\("mangrove"\)}{a.by.as_deref() == Some("rustyfiles")}' crates/rf-app/src/addons.rs

# the logo
cp "$here/brand/mangrove.svg" "$here/brand/mangrove-small.svg" "$here/brand/mangrove-wordmark.svg" \
    "$here/brand/mangrove.ico" "$here/brand/mangrove.png" crates/rf-app/assets/

# only what changed is written, so its time moves and nothing else's does
find . \( -type f -o -type l \) | while IFS= read -r f; do
    if [ -L "$f" ] || [ -L "$dst/$f" ] || ! cmp -s "$f" "$dst/$f"; then
        mkdir -p "$dst/$(dirname "$f")"
        rm -f "$dst/$f"
        cp -P "$f" "$dst/$f"
    fi
done
# and what the tree no longer has goes (the build output, and what the copy above leaves out, stay)
(cd "$dst" && find . \( -path ./target -o -path ./macos/build -o -path ./macos/.build -o -name .git -o -name node_modules \) -prune -o \( -type f -o -type l \) -print) | while IFS= read -r f; do
    [ -e "$f" ] || [ -L "$f" ] || rm -f "$dst/$f"
done
echo "$dst"
