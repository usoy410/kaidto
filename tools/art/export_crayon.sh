#!/usr/bin/env bash
# Mechanical export only: preserve generated originals; crop, resize and pad.
set -euo pipefail
cd "$(dirname "$0")/../.."
art_source=assets/raw/crayon
preview_output=build/legacy-crayon
mkdir -p "$preview_output"
touch "$preview_output/.gdignore"
player_output="$preview_output/characters/player"
export_tmp=$(mktemp -d)
trap 'rm -rf "$export_tmp"' EXIT

# All character frames share (64,116) as the foot anchor. The visible standing
# body is 84px tall, matching the old 83px sprite rather than its empty frame.
export_character() {
    local source=$1 target=$2 height=$3
    local bounds
    mkdir -p "$(dirname "$target")"
    # Generated PNGs can contain almost transparent noise far from the body.
    # Measure a 5% alpha silhouette, but retain original colors/alpha in the crop.
    bounds=$(magick "$source" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
    magick "$source" -crop "$bounds" +repage -filter Lanczos -resize "x$height" \
        -trim +repage \
        -background none -gravity south -extent 128x116 \
        -gravity north -extent 128x128 "$target"
}

for direction in down up left right; do
    for pose in idle crouch; do
        height=84
        if [[ $pose == crouch ]]; then height=68; fi
        export_character "$art_source/characters/kaidto/${pose}_${direction}/kaidto_${pose}_${direction}_v001.png" \
            "$player_output/$pose/kaidto_${pose}_${direction}_v001.png" "$height"
    done
    # Source sheets have four equal cells in reading order. Crop before trim so
    # no neighbor enters a frame; normalize all frames to the same foot anchor.
    magick "$art_source/characters/kaidto/walk_${direction}/kaidto_walk_${direction}_v001.png" \
        -crop 2x2@ +repage "$export_tmp/${direction}_%d.png"
    for frame in 0 1 2 3; do
        export_character "$export_tmp/${direction}_${frame}.png" \
            "$player_output/walk/kaidto_walk_${direction}_0${frame}_v001.png" 84
    done
done

terrain_output="$preview_output/environment/terrain"
props_output="$preview_output/environment/props"
house_output="$preview_output/buildings"
mkdir -p "$terrain_output" "$props_output" "$house_output"
for terrain in grass dirt; do
    terrain_source="$art_source/environment/terrain/${terrain}_v001.png"
    bounds=$(magick "$terrain_source" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
    magick "$terrain_source" -crop "$bounds" +repage \
        -filter Lanczos -resize '256x128!' "$terrain_output/${terrain}_v001.png"
done
magick "$art_source/environment/props/hiding_bush_v001.png" -trim +repage \
    -filter Lanczos -resize 200x128 -background none -gravity south -extent 208x144 \
    "$props_output/hiding_bush_v001.png"
magick "$art_source/environment/props/base_tree_v001.png" -trim +repage \
    -filter Lanczos -resize 264x360 -background none -gravity south -extent 272x384 \
    "$props_output/base_tree_v001.png"
magick "$art_source/environment/buildings/nipa_house_v001.png" -trim +repage \
    -filter Lanczos -resize 496x496 -background none -gravity center -extent 512x512 \
    "$house_output/nipa_house_v001.png"

# House variants retain their own silhouette, with a shared 512px frame.
for house in timber bungalow amakan; do
    source="$art_source/environment/buildings/${house}_house_v001.png"
    bounds=$(magick "$source" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
    magick "$source" -crop "$bounds" +repage -filter Lanczos -resize 464x464 \
        -background none -gravity center -extent 512x512 \
        "$house_output/${house}_house_v001.png"
done

# GitHub-readable contact sheets and a looping preview at 7 frames per second.
review_output="$preview_output/previews"
mkdir -p "$review_output"
magick montage "$player_output"/idle/*.png "$player_output"/crouch/*.png \
    -background '#f4ead6' -geometry 128x128+8+8 -tile 4x2 "$review_output/character_poses.png"
magick montage "$player_output"/walk/*.png -background '#f4ead6' \
    -geometry 128x128+8+8 -tile 4x4 "$review_output/walk_frames.png"
for frame in 0 1 2 3; do
    magick "$player_output/walk/kaidto_walk_down_0${frame}_v001.png" \
        "$player_output/walk/kaidto_walk_left_0${frame}_v001.png" \
        "$player_output/walk/kaidto_walk_right_0${frame}_v001.png" \
        "$player_output/walk/kaidto_walk_up_0${frame}_v001.png" \
        +append -background '#f4ead6' -alpha remove -alpha off \
        -resize 200% "$export_tmp/preview_$frame.png"
done
magick -delay 14 "$export_tmp"/preview_*.png -loop 0 "$review_output/walking_preview.gif"

magick montage "$house_output"/{nipa,timber,bungalow,amakan}_house_v001.png \
    -background '#f4ead6' -geometry 384x384+8+8 -tile 2x2 \
    "$review_output/house_variants.png"

# Rock variants share a (48,60) ground anchor; keep original aspect ratios.
for spec in mossy:88x56 angular:62x60 cluster:72x40; do
    kind=${spec%%:*}
    size=${spec#*:}
    source="$art_source/environment/props/rock_${kind}_v001.png"
    bounds=$(magick "$source" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
    magick "$source" -crop "$bounds" +repage -filter Lanczos -resize "$size" \
        -background none -gravity south -extent 96x60 -gravity north -extent 96x64 \
        "$props_output/rock_${kind}_v001.png"
done
magick montage "$props_output"/rock_{mossy,angular,cluster}_v001.png \
    -background '#f4ead6' -geometry 288x192+16+16 -tile 3x1 "$review_output/rock_variants.png"

# Landmark narra and coconut palm retain separate ground anchors and scales.
for spec in old_narra:480x400:512x432:512x448 coconut_palm:216x320:224x336:224x352; do
    IFS=: read -r kind size ground_frame final_frame <<< "$spec"
    source="$art_source/environment/props/${kind}_v001.png"
    bounds=$(magick "$source" -alpha extract -threshold 5% -trim -format '%wx%h%O' info:)
    magick "$source" -crop "$bounds" +repage -filter Lanczos -resize "$size" \
        -background none -gravity south -extent "$ground_frame" -gravity north -extent "$final_frame" \
        "$props_output/${kind}_v001.png"
done
magick montage "$props_output"/{base_tree,old_narra,coconut_palm}_v001.png \
    -background '#f4ead6' -geometry 512x448+12+12 -tile 3x1 "$review_output/tree_family.png"
