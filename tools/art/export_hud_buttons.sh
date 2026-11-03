#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
for icon in pause identify; do
  magick "assets/raw/crayon/ui/${icon}_button_v001.png" -resize 256x256 "assets/ui/crayon/${icon}_button_v001.png"
done

for icon in pause_icon_v002 stamina_arm_v001; do
  magick "assets/raw/crayon/ui/${icon}.png" -resize 256x256 "assets/ui/crayon/${icon}.png"
done
