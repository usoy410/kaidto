#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
for icon in pause identify; do
  magick "assets/raw/crayon/ui/${icon}_button_v001.png" -resize 256x256 "assets/ui/crayon/${icon}_button_v001.png"
done

magick "assets/raw/crayon/ui/pause_icon_v002.png" -resize 256x256 "assets/ui/crayon/pause_icon_v002.png"
