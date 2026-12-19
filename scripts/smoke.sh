#!/bin/bash
# Starts a built add-on the way rustyfiles does and checks what rustyfiles relies on: it prints
# the address of its page, the page answers, and it ends when its stdin closes.
# usage: smoke.sh <id> <payload folder> [base folder]    SMOKE_WRAP="xvfb-run -a" for a display
set -eu
id=$1 payload=$2 base=${3:-}
hold=90
work=$(mktemp -d)
cp -R "$payload" "$work/version"
case "$(uname -s)" in
MINGW* | MSYS* | CYGWIN*)
    program="$work/version/$id.exe"
    [ -z "$base" ] || { cp -R "$base" "$work/base-smoke"; cmd //C mklink //J "$(cygpath -w "$work/version/base")" "$(cygpath -w "$work/base-smoke")" >/dev/null; }
    ;;
*)
    program="$work/version/$id"
    [ -z "$base" ] || { cp -R "$base" "$work/base-smoke"; ln -s ../base-smoke "$work/version/base"; }
    ;;
esac
# stdin stays open for $hold seconds, then closes: the add-on has to end by itself
(sleep "$hold") | ${SMOKE_WRAP:-} "$program" --serve --theme dark --lang en > "$work/out.txt" 2> "$work/err.txt" &
pid=$!
address=
for second in $(seq 1 $((hold - 15))); do
    address=$(grep -o 'http://127\.0\.0\.1:[0-9]*[^[:space:]]*' "$work/out.txt" 2>/dev/null | head -1 || true)
    [ -z "$address" ] || break
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
done
if [ -z "$address" ]; then
    echo "no address after ${second}s" >&2
    tail -20 "$work/err.txt" >&2 || true
    exit 1
fi
status=$(curl -s -o /dev/null -w '%{http_code}' "$address")
echo "address after ${second}s, page answers $status"
case "$status" in 200 | 303) ;; *) exit 1 ;; esac
for wait in $(seq 1 $((hold + 30))); do
    kill -0 "$pid" 2>/dev/null || { echo "ended after its stdin closed"; exit 0; }
    sleep 1
done
echo "still running after its stdin closed" >&2
exit 1
