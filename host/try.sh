#!/bin/bash
# Starts a built rustyfiles with the demo add-on in a tab, in a copy with settings of its own,
# takes a picture of the screen and counts the demo page's colour in it: the page is green
# (#0a7d3c) and nothing else in rustyfiles is, so a count means the page is on screen.
# usage: try.sh <folder with rustyfiles> <demo add-on program> <picture.png>
# (Linux: run it under xvfb-run, with ImageMagick installed)
set -eu
app=$1 demo=$2 shot=$3
work=$(mktemp -d)
case "$(uname -s)" in MINGW* | MSYS* | CYGWIN*) exe=.exe ;; *) exe= ;; esac
addon="$work/config/addons/demo"
mkdir -p "$addon/1.0.0" "$(dirname "$shot")"
cp "$demo" "$addon/1.0.0/demo$exe"
printf '{"id":"demo","name":"Demo add-on","version":"1.0.0","license":"MIT","source":"https://example.com"}\n' > "$addon/addon.json"
printf '{"version":"1.0.0","exe":"demo%s"}\n' "$exe" > "$addon/installed.json"
export RUSTYFILES_MULTI_INSTANCE=1 RUSTYFILES_CONFIG_DIR="$work/config"
[ -z "$exe" ] || RUSTYFILES_CONFIG_DIR=$(cygpath -w "$work/config")
"$app/rustyfiles$exe" rustyfiles:addon/demo > "$work/app.log" 2>&1 &
pid=$!
sleep 45
kill -0 "$pid" 2>/dev/null || { echo "rustyfiles did not stay up" >&2; tail -30 "$work/app.log" >&2; exit 1; }
if [ -n "$exe" ]; then
    green=$(SHOT=$(cygpath -w "$shot") powershell.exe -NoProfile -NonInteractive -Command '
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $screen = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $picture = New-Object System.Drawing.Bitmap $screen.Width, $screen.Height
        [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($screen.Left, $screen.Top, 0, 0, $picture.Size)
        $picture.Save($env:SHOT)
        $count = 0
        for ($y = 0; $y -lt $picture.Height; $y += 8) { for ($x = 0; $x -lt $picture.Width; $x += 8) {
            $p = $picture.GetPixel($x, $y); if ($p.R -eq 10 -and $p.G -eq 125 -and $p.B -eq 60) { $count++ } } }
        $count' | tr -d '\r')
else
    import -window root "$shot"
    green=$(convert "$shot" -fill black +opaque '#0a7d3c' -fill white -opaque '#0a7d3c' -sample 12.5% -format '%[fx:int(mean*w*h)]' info:)
fi
kill "$pid" 2>/dev/null || true
echo "the demo page's colour at $green sampled points"
tail -5 "$work/app.log" || true
[ "${green:-0}" -gt 200 ] || { echo "the add-on's page is not on screen" >&2; exit 1; }
