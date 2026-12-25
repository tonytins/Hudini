#!/usr/bin/env bash
# Builds every step of the tutorials, since DocC only shows their code. Runs on macOS and Linux.
#
# Usage: Scripts/build-tutorial.sh            (every step)
#        Scripts/build-tutorial.sh --play     (only the finished game, and open it)
#
# Each step whose files make a program becomes one, named after the step's file, such as work-11-main. They're
# built at once, against this checkout. The finished game is also built with the Package.swift the tutorial shows.
# SCRATCH_PATH picks where it all goes.
set -euo pipefail
cd "$(dirname "$0")/.."

root=$PWD
play=${1:-}
tutorials=Sources/Hudini/Hudini.docc/Tutorials
scratch=${SCRATCH_PATH:-.build/tutorial}
mkdir -p "$scratch"
scratch=$(cd "$scratch" && pwd)

fail() {
    echo "$*" >&2
    exit 1
}

[[ $# -eq 0 || ( $# -eq 1 && $play == --play ) ]] || fail "Usage: Scripts/build-tutorial.sh [--play]"

# What a reader has so far, and every step's program. Made again each time, and the build itself is kept.
state=$scratch/state
steps=$scratch/steps
rm -rf "$state" "$steps/Sources"
mkdir -p "$state/Windows" "$steps/Sources"

order=$(sed -n 's/.*@TutorialReference(tutorial: "doc:\(.*\)").*/\1/p' "$tutorials/Hudini.tutorial")
[[ -n $order ]] || fail "Hudini.tutorial lists no tutorials."

names=()
used=" "
for tutorial in $order; do
    [[ -f $tutorials/$tutorial.tutorial ]] || fail "There's no $tutorial.tutorial."
    while IFS='|' read -r name file; do
        [[ -f $tutorials/Code/$file ]] || fail "$tutorial shows $file, which isn't in Code."
        used+="$file "
        case $name in
        Terminal) continue ;;
        *.uix | *.xml) cp "$tutorials/Code/$file" "$state/Windows/$name" ;;
        *) cp "$tutorials/Code/$file" "$state/$name" ;;
        esac
        [[ -f $state/main.swift ]] || continue
        step=${file%.*}
        names+=("$step")
        mkdir "$steps/Sources/$step"
        cp -R "$state/." "$steps/Sources/$step"
        rm -f "$steps/Sources/$step/Package.swift"
    done < <(sed -n 's/.*@Code(name: "\([^"]*\)", file: "\([^"]*\)".*/\1|\2/p' "$tutorials/$tutorial.tutorial")
done
[[ ${#names[@]} -gt 0 ]] || fail "No step makes a program."
for file in "$tutorials"/Code/*; do
    [[ $used == *" ${file##*/} "* ]] || fail "No step shows ${file##*/}."
done

{
    cat <<SWIFT
// swift-tools-version: 6.3
import PackageDescription

let steps = [
$(printf '    "%s",\n' "${names[@]}")
]
let package = Package(
    name: "TutorialSteps",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Hudini", path: "$root"),
        .package(url: "https://github.com/tonytins/raylib-swift", branch: "main"),
    ],
    targets: steps.map { step in
        .executableTarget(
            name: step,
            dependencies: [
                .product(name: "Hudini", package: "Hudini"),
                .product(name: "Raylib", package: "raylib-swift"),
            ],
            resources: [.copy("Windows")],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        )
    }
)
SWIFT
} >"$steps/Package.swift"

# The finished game, as a reader has it, but for this checkout in place of the one on GitHub.
finished=$scratch/finished/LemonadeStand
hudini='.package(url: "https://github.com/tonytins/Hudini", branch: "main")'
grep -qF "$hudini" "$state/Package.swift" || fail "The tutorial's Package.swift doesn't ask for Hudini as expected."
rm -rf "$finished/Sources"
mkdir -p "$finished/Sources/LemonadeStand"
cp -R "$state/." "$finished/Sources/LemonadeStand"
rm "$finished/Sources/LemonadeStand/Package.swift"
while IFS= read -r line; do
    echo "${line/"$hudini"/.package(name: \"Hudini\", path: \"$root\")}"
done <"$state/Package.swift" >"$finished/Package.swift"

[[ -z $play ]] || exec swift run --package-path "$finished"

echo "Building ${#names[@]} steps, and the finished game."
status=0
swift build --package-path "$finished" >"$scratch/finished.log" 2>&1 &
game=$!
swift build --package-path "$steps" >"$scratch/steps.log" 2>&1 || status=1
wait "$game" || status=1
if [[ $status -ne 0 ]] || grep -hE 'Sources/[^ ]*: *(.\[[0-9;]*m)*warning:' "$scratch"/*.log | grep -v "$root/Sources/Hudini/"; then
    grep -hE "error|warning" "$scratch"/*.log >&2 || cat "$scratch"/*.log >&2
    fail "The tutorial has a step that doesn't build cleanly."
fi
echo "Every step builds."
