#!/usr/bin/env bash
# Preserve the original artwork; normalize a small reusable prop for review.
set -euo pipefail
cd "$(dirname "$0")/../.."
source_png=assets/raw/crayon/environment/props/bamboo_fence_v001.png
output_png=assets/sprites/environment/crayon/props/bamboo_fence_v001.png
bounds=$(magick "$source_png" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
magick "$source_png" -crop "$bounds" +repage -filter Lanczos -resize 144x128 \
    -background none -gravity south -extent 160x136 -gravity north -extent 160x144 "$output_png"
