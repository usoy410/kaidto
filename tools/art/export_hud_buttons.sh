#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
for icon in pause identify; do
  magick "assets/raw/crayon/ui/${icon}_button_v001.png" -resize 256x256 "assets/ui/crayon/${icon}_button_v001.png"
done
