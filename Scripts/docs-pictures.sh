#!/usr/bin/env bash
# Retakes the documentation's pictures from running code: the snippets in Snippets, and the demo's scenes.
#
# Usage: Scripts/docs-pictures.sh [picture...]     (default: all of them)
#
# It runs on Linux and draws to a display of its own, so nothing shows on yours. It needs Xvfb, xdpyinfo,
# xdotool, and ImageMagick: apt-get install xvfb x11-utils xdotool imagemagick libgl1-mesa-dri
# DISPLAY_NUMBER picks another display than :98, and SCRATCH_PATH where Swift builds.
#
# To add a picture, add a line to `pictures` below. When they pass 2 MB together, save the largest as .jpg:
# everyone who depends on Hudini downloads them.
set -euo pipefail
cd "$(dirname "$0")/.."

# name.png or name.jpg | snippet or scene | which one | what to do first, with xdotool (snippets only) | crop
# A crop is ImageMagick's, WIDTHxHEIGHT+X+Y, from the top left. Leave it out to keep the whole picture.
pictures=(
    "getting-started.png|snippet|GettingStarted|"
    "getting-started-welcome.png|snippet|GettingStarted|type --delay 60 Maya; key Return"
    "demo-menu.png|scene|menu||640x480+192+144"
    "demo-sims.png|scene|live|"
    "demo-city.png|scene|citybudget|"
    "demo-pearos.png|scene|pearosmenu||760x570+0+0"
)

out=Sources/Hudini/Hudini.docc/Resources
scratch=${SCRATCH_PATH:-.build/docs-pictures}
budget=$((2 * 1024 * 1024))
export DISPLAY=":${DISPLAY_NUMBER:-98}"

fail() {
    echo "$*" >&2
    exit 1
}

for tool in Xvfb xdpyinfo xdotool import convert; do
    command -v "$tool" >/dev/null || fail "$tool is missing. See the top of this script for what to install."
done
[[ ! -e /tmp/.X11-unix/X${DISPLAY#:} ]] || fail "Display $DISPLAY is taken. Pick another with DISPLAY_NUMBER."

wanted=()
for picture in "${pictures[@]}"; do
    file=${picture%%|*}
    if [[ $# -eq 0 || " $* " == *" ${file%.*} "* ]]; then
        wanted+=("$picture")
    fi
done
[[ $# -eq ${#wanted[@]} || $# -eq 0 ]] || fail "No such picture. Name them as in the script, without .png or .jpg."

swift build --scratch-path "$scratch/hudini" &
build=$!
swift build --package-path Demo --scratch-path "$scratch/demo"
wait "$build"
snippets=$(swift build --scratch-path "$scratch/hudini" --show-bin-path)
demo=$(swift build --package-path Demo --scratch-path "$scratch/demo" --show-bin-path)/hudini-demo

work=$(mktemp -d)
Xvfb "$DISPLAY" -screen 0 1280x1024x24 -nolisten tcp 2>/dev/null &
display=$!
app=
trap '[[ -z $app ]] || kill "$app" 2>/dev/null; kill "$display" 2>/dev/null; rm -rf "$work"' EXIT
for _ in $(seq 50); do
    xdpyinfo >/dev/null 2>&1 && break
    sleep 0.1
done

for picture in "${wanted[@]}"; do
    IFS='|' read -r file kind which actions crop <<<"$picture"
    shot=$work/shot.png
    rm -f "$shot"
    case $kind in
    scene)
        "$demo" --scene "$which" --screenshot "$shot" 2>"$work/log" || fail "$file: $(cat "$work/log")"
        ;;
    snippet)
        "$snippets/$which" >"$work/log" 2>&1 &
        app=$!
        window=$(timeout 15 xdotool search --sync --onlyvisible --name . | head -1)
        # Time to draw, and for a snippet that stops at once to do so.
        sleep 1
        kill -0 "$app" 2>/dev/null || fail "$file: $which stopped: $(cat "$work/log")"
        xdotool windowfocus "$window"
        while read -r action; do
            # Unquoted, since it's a command and its arguments.
            [[ -z $action ]] || xdotool $action
            sleep 0.3
        done < <(tr ';' '\n' <<<"$actions")
        import -window "$window" "$shot"
        kill "$app"
        wait "$app" 2>/dev/null || true
        app=
        ;;
    esac
    # A blank picture is one color.
    [[ $(identify -format %k "$shot") -gt 8 ]] || fail "$file came out blank."
    [[ -z $crop ]] || convert "$shot" -crop "$crop" +repage "$shot"
    convert "$shot" -strip -quality 90 "$out/$file"
    echo "$file $(($(stat -c %s "$out/$file") / 1024)) KB"
done

total=$(find "$out" -type f -exec cat {} + | wc -c)
echo "$((total / 1024)) KB in all"
[[ $total -le $budget ]] || fail "That's past 2 MB. Save the largest as .jpg, or leave some out."
