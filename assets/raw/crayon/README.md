# Crayon source artwork

The owner approved `characters/kaidto/idle_down/kaidto_idle_down_v001.png`
as the style reference, then authorized completing the planned set sequentially.
Every subsequent source was generated individually and inspected before export.
The remaining assets are a first implementation for visual review, not individual
user approvals. Original PNGs are retained without modification.

## Playmate sources

`characters/playmates/{junjun,carlo,maya,carla}_v001.png` are individually generated
3-column × 4-row sheets. Rows: front, left, right, back. Columns: idle, step A,
step B. Run `python3 tools/art/export_playmates.py` for normalized 84px bodies in
128px frames, native SpriteFrames resources, lineup and looping previews.
Carlo and Carla use complementary blue/cream outfits as twins.

## Crouch source sheets

`characters/crouch/{kaidto,junjun,carlo,maya,carla}_v001.png` each contain a 3×4
sheet: rows front/left/right/back; columns crouch idle/step A/step B. Export with
`python3 tools/art/export_crouch.py`. Crouched bodies are 68px tall with the same
foot anchor as the 84px standing bodies. Earlier player crouch originals remain
archived in the existing Kaidto directories.

## Organization

- `characters/kaidto/idle_{direction}/`: four standalone idle views.
- `characters/kaidto/walk_{direction}/`: four-frame 2×2 source sheets, reading order.
- `characters/kaidto/crouch_{direction}/`: four standalone crouch views.
- `environment/terrain/`: grass and dirt ground samples.
- `environment/props/`: hiding bush, base tree, old narra, coconut palm, mossy boulder, angular stone and river-stone cluster.
- `environment/buildings/`: nipa, teal timber, concrete bungalow and woven amakan houses.

Directions are `down`, `up`, `left`, and `right`; filenames use version `v001`.
New revisions should use a new version rather than overwrite approved sources.
`.gdignore` keeps full-resolution sources out of Godot imports and exports.

## Export

Run `bash tools/art/export_crayon.sh` from the repository (requires ImageMagick 7).
It crops transparent margins, sizes game exports, and generates GitHub previews.
Character crop bounds use a 5% alpha silhouette so faint stray source pixels do
not shift the body. Source colors and alpha within the crop are retained.

Player frames are 128×128, with standing art about 84px tall and crouching art
about 68px tall. All share foot anchor (64,116). The centered AnimatedSprite2D
has offset (0,-52), with no additional position offset, placing feet at its
parent origin for Y sorting. Linear texture filtering preserves the crayon edges.

The original `assets/sprites/characters/player/crayon/review/` export remains the
first review copy. Runtime animations use the separate `idle/`, `walk/`, and
`crouch/` folders. Do not substitute the original review copy into the animation
set: its scale differs from the normalized game exports.

See [the gallery](../../../docs/art/crayon/README.md) for previews and limitations.

## Bamboo fence review asset

`environment/props/bamboo_fence_v001.png` is one individually generated fence,
using the existing nipa house as the visual reference. The original is preserved.
`bash tools/art/export_bamboo_fence.sh` makes its 160×144 game frame (96×128 visible
silhouette). This first fence is for review before village placement or variants.

## Action controls and carried flashlight

`ui/crouch_button_v001.png` and `ui/flashlight_button_v001.png` preserve generated
wooden-button illustrations referenced from the existing action controls.
`props/handheld_flashlight_v001.png` preserves the matching isolated crayon prop.
`tools/art/export_action_props.sh` normalizes buttons to 256×256 and the carried
prop to 24×12. Existing character sources remain unchanged; runtime composition
places the prop under a small crop of the original hand.
