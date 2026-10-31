#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
raw=assets/raw/crayon/environment/lighting
out=assets/sprites/environment/crayon/lighting
mkdir -p "$out"
magick "$raw/porch_bulb_v001.png" -trim +repage -resize 40x40 -gravity center -background none -extent 48x48 "$out/porch_bulb_v001.png"
magick "$raw/lane_pole_v001.png" -trim +repage -resize 60x156 -gravity center -background none -extent 64x160 "$out/lane_pole_v001.png"
magick "$raw/kerosene_lantern_v001.png" -trim +repage -resize 32x46 -gravity center -background none -extent 36x48 "$out/kerosene_lantern_v001.png"
raw=assets/raw/crayon/characters/residents
out=assets/sprites/characters/residents/crayon
mkdir -p "$out"
for resident in aling_nena mang_bert; do
  # Crop to the opaque drawing's bounding box before scaling; soft transparent
  # source margins must not make an adult shorter than a child at runtime.
  bounds=$(magick "$raw/${resident}_v001.png" -alpha extract -threshold 50% -format '%@' info:)
  magick "$raw/${resident}_v001.png" -crop "$bounds" +repage -resize 70x112 -gravity south -background none -extent 80x120 "$out/${resident}_v001.png"
done
magick "$raw/yard_chicken_v001.png" -trim +repage -resize 38x32 -gravity south -background none -extent 40x36 "$out/yard_chicken_v001.png"
