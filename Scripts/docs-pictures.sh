#!/usr/bin/env bash
# Retakes the documentation's pictures from running code: the snippets in Snippets, the demo's scenes, and the
# tutorials' steps, which Scripts/build-tutorial.sh builds.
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

# name.png or name.jpg | snippet, step, or scene | which one | what to do first (not for scenes) | crop
# Actions run in order: move X Y, from the window's corner, click BUTTON, key NAME, type WORD, and wait SECONDS.
# A crop is ImageMagick's, WIDTHxHEIGHT+X+Y, from the top left. Leave it out to keep the whole picture.
pictures=(
    "getting-started.png|snippet|GettingStarted|"
    "getting-started-welcome.png|snippet|GettingStarted|type Maya; key Return"
    "frame-loop.png|snippet|FrameLoop|move 420 150; click 1; move 470 260; click 1; move 330 300; click 1; move 560 200; click 1; move 560 80; click 1"
    "in-code.png|snippet|InCode|"
    "controls.png|snippet|Controls|"
    "controls-popup.png|snippet|Controls|move 300 170; click 1; move 300 240"
    "forms.png|snippet|Forms|key Tab; type secret"
    "layout.png|snippet|Layout|"
    "scenes.png|snippet|Scenes|"
    "scenes-recruit.png|snippet|Scenes|move 350 91; click 1; move 350 153; click 1; move 364 345; click 1; move 480 385"
    "panels-live.png|snippet|Panels|"
    "panels-build.png|snippet|Panels|move 50 228; click 1; move 500 60"
    "windows.png|snippet|Windows|move 280 260; click 1"
    "shell-menu.png|snippet|Shells|key Tab; key Tab; key Return"
    "shell-hud.png|snippet|Shells|move 80 195; click 1; move 120 90; click 1; move 210 110; click 1; move 330 80; click 1; move 420 250; click 1; move 250 270; click 1"
    "drawer-goals.png|snippet|Drawers|move 330 120; click 1; move 400 200; click 1; move 300 260; click 1; move 480 90; click 1; move 540 240; click 1; move 450 300; click 1; move 570 150; click 1; key g; wait 0.4"
    "drawer-pickers.png|snippet|Drawers|move 90 120; click 1; move 200 200; click 1; move 300 90; click 1; move 140 290; click 1; move 330 260; click 1; key p; wait 0.4"
    "menus.png|snippet|Menus|move 110 12; click 1; move 130 40"
    "good-interface.png|snippet|GoodInterface|"
    "themes.png|snippet|Themes|"
    "keyboard.png|snippet|Keyboard|key Tab; key Tab; key Tab"
    "larger-text.png|snippet|LargerText|"
    "larger-text-200.png|snippet|LargerText|key 4"
    "drawing-parts.png|snippet|DrawingParts|"
    "stand-world.png|step|open-04-main|"
    "stand-open.png|step|open-09-main|"
    "stand-count.png|step|work-04-main|"
    "stand-broke.png|step|work-07-main|move 108 160; click 1; click 1; move 200 300"
    "stand-work.png|step|work-11-main|move 112 151; click 1; move 200 300; wait 4"
    "stand-book.png|step|ask-05-main|move 112 151; click 1; move 108 196; click 1; move 236 196; click 1; move 200 340; wait 4.2"
    "stand-ask.png|step|ask-07-main|move 112 151; click 1; move 48 55; click 1; move 200 380; wait 3.2"
    "stand-day.png|step|look-02-main|"
    "stand-till.png|step|look-04-stand|"
    "stand-dusk.png|step|look-08-main|move 112 159; click 1; move 240 204; click 1; move 57 266; click 1; move 200 340; wait 4.2"
    "map-tools.png|snippet|MapTools|"
    "map-confirm.png|snippet|MapTools|move 129 321; click 1; move 480 60"
    "demo-menu.png|scene|menu||640x632+192+68"
    "demo-sims.png|scene|live|"
    "demo-city.png|scene|citybudget|"
    "demo-city-drawer.png|scene|citymilestones|"
    "demo-city-menu.png|scene|citymenusettings|"
    "stand-pause.png|scene|lemonadeevening|"
    "demo-pearos.png|scene|pearosmenu||760x570+0+0"
    "demo-station.png|scene|stationboarding|"
    "demo-opal.png|scene|opalstep||752x500+0+0"
)

out=Sources/Hudini/Hudini.docc/Resources
scratch=${SCRATCH_PATH:-.build/docs-pictures}
budget=$((2 * 1024 * 1024))
export DISPLAY=":${DISPLAY_NUMBER:-98}"

fail() {
    echo "$*" >&2
    exit 1
}

# A click or a key is held for a few frames, since a program that looks once a frame can miss a quick one.
act() {
    case ${1:-} in
    "") ;;
    move) xdotool mousemove --window "$window" "$2" "$3" ;;
    click) xdotool mousedown "$2" sleep 0.1 mouseup "$2" ;;
    key) xdotool keydown "$2" sleep 0.1 keyup "$2" ;;
    type) xdotool type --delay 60 "$2" ;;
    wait) sleep "$2" ;;
    *) fail "Unknown action: $*" ;;
    esac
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
steps=$scratch/tutorial/steps
if [[ " ${wanted[*]}" == *"|step|"* ]]; then
    SCRATCH_PATH=$scratch/tutorial Scripts/build-tutorial.sh
    steps=$(swift build --package-path "$steps" --show-bin-path)
fi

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
    snippet | step)
        program=$snippets/$which
        [[ $kind == snippet ]] || program=$steps/$which
        "$program" >"$work/log" 2>&1 &
        app=$!
        window=$(timeout 15 xdotool search --sync --onlyvisible --name . | head -1)
        # Time to draw, and for a snippet that stops at once to do so.
        sleep 1
        kill -0 "$app" 2>/dev/null || fail "$file: $which stopped: $(cat "$work/log")"
        xdotool windowfocus "$window"
        while read -r action; do
            act $action
            sleep 0.3
        done < <(tr ';' '\n' <<<"$actions")
        import -window "$window" "$shot"
        kill "$app"
        wait "$app" 2>/dev/null || true
        app=
        ;;
    esac
    # A blank picture is one color.
    [[ $(identify -format %k "$shot") -gt 3 ]] || fail "$file came out blank."
    [[ -z $crop ]] || convert "$shot" -crop "$crop" +repage "$shot"
    convert "$shot" -strip -define png:exclude-chunks=date,time -quality 90 "$out/$file"
    echo "$file $(($(stat -c %s "$out/$file") / 1024)) KB"
done

total=$(find "$out" -type f -exec cat {} + | wc -c)
echo "$((total / 1024)) KB in all"
[[ $total -le $budget ]] || fail "That's past 2 MB. Save the largest as .jpg, or leave some out."
