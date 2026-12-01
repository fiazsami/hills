#!/bin/bash
# Proves a change to how Hills is drawn left the picture alone.
#
# Builds tools/seamshot.m against the sources at <ref> and against the working
# tree, renders the same stills with each, and compares them pixel for pixel.
# Both sides draw with OpenGL on this machine, so they should agree exactly or
# to within rounding; what they render and why is described in seamshot.m.
#
#   tools/seamcheck.sh <ref> [largest-difference [percent-differing]]
#
# The limits are what still counts as the same picture, in every shot: the
# largest difference in any channel of any pixel, out of 255, and the share of
# pixels allowed to differ at all. Both default to 0, which is the right
# setting for a change that should not move a single bit. A change to how a
# matrix is computed will move the last bit of it, and with it a few edges by
# a pixel; that wants limits chosen by looking at what the run prints.
#
# Exit 0 = the same picture, 1 = different, 2 = a build or a run failed.
#
# The tool itself always comes from the working tree, on both sides: only the
# saver's sources are taken from <ref>. It needs a GPU and a window server, so
# it is a local check and not part of the tests workflow.
set -uo pipefail
cd "$(dirname "$0")/.."
[ $# -ge 1 ] || { echo "usage: tools/seamcheck.sh <ref> [largest-difference [percent-differing]]" >&2; exit 2; }
sha=$(git rev-parse --verify "$1^{commit}") || exit 2
largest=${2:-0}
percent=${3:-0}

OUT=$PWD/.seam-build
rm -rf "$OUT"
mkdir -p "$OUT/ref-tree" || exit 2
git archive "$sha" "Source Code" Resources | tar -x -C "$OUT/ref-tree" || exit 2

# build <source-root> <side>: one binary per side, beside links to the
# resources, because an unbundled tool's main bundle is the directory it is in
# and that is where Hills looks for its height map, textures and defaults.
build() {
    local root=$1 side=$OUT/$2
    mkdir -p "$side/shots" || return 1
    local f
    for f in "$root"/Resources/*; do ln -s "$f" "$side/$(basename "$f")" || return 1; done

    # Everything but the two hosts' own files: the scene, what it draws, and
    # whatever draws it at this ref.
    local sources=()
    for f in Scene Camera HeightField SkyDome HillsGLRenderer; do
        [ -f "$root/Source Code/$f.m" ] && sources+=("$root/Source Code/$f.m")
    done
    [ -f "$root/Source Code/HillsMatrix.c" ] && sources+=("$root/Source Code/HillsMatrix.c")

    local objects=() n=0 src
    for src in "${sources[@]}" tools/seamshot.m; do
        n=$((n + 1))
        case "$src" in
            *.c) xcrun clang -w -I"$root/Source Code" -c "$src" -o "$side/$n.o" || return 1 ;;
            *)   xcrun clang -w -fobjc-arc -include "$root/Source Code/Hills_Prefix.pch" \
                     -I"$root/Source Code" -c "$src" -o "$side/$n.o" || return 1 ;;
        esac
        objects+=("$side/$n.o")
    done
    xcrun clang "${objects[@]}" -framework Cocoa -framework OpenGL -framework GLKit \
        -o "$side/seamshot" || return 1
    (cd "$side" && ./seamshot shots)
}

build "$OUT/ref-tree" ref || { echo "seamcheck: could not render $1" >&2; exit 2; }
build "$PWD" new          || { echo "seamcheck: could not render the working tree" >&2; exit 2; }

"$OUT/new/seamshot" --compare "$OUT/ref/shots" "$OUT/new/shots" "$largest" "$percent"
code=$?
case $code in
    0) echo "seamcheck: same picture as $1" ;;
    1) echo "seamcheck: DIFFERENT from $1 -- images are in .seam-build/{ref,new}/shots" ;;
    *) echo "seamcheck: comparison failed" >&2; code=2 ;;
esac
exit $code
