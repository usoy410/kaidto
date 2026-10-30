#!/usr/bin/env bash
# Mechanical exports; preserve full-resolution generated originals.
set -euo pipefail
cd "$(dirname "$0")/../.."
for name in crouch_button flashlight_button; do
    magick "assets/raw/crayon/ui/${name}_v001.png" -trim +repage -resize 248x248 \
        -background none -gravity center -extent 256x256 "assets/ui/crayon/${name}_v001.png"
done
magick assets/raw/crayon/props/handheld_flashlight_v001.png -trim +repage -resize 24x12 \
    -background none -gravity center -extent 24x12 assets/sprites/characters/common/crayon/handheld_flashlight_v001.png
