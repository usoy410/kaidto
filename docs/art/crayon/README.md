# Kaidto crayon asset gallery

The crayon art set: a four-facing player with idle, walk and crouch poses,
plus grass, dirt, houses, trees and hiding bushes in the compact barrio. Sources
and game exports are stored separately, with versioned names.

## In the game

The board now uses 121 native 256×128 tiles instead of 27 large 920×460 tiles.
Its ground bounds are 2816×1408 world pixels (previously 4140×2300), with about
65% less painted ground area. Actor and prop artwork keeps its intended scale;
houses, paths, patrol points, bushes and all eight base trees were repositioned.

![Compact crayon village overview](compact_village_overview.png)

Kaidto uses the new artwork in the barrio map. Movement and flashlight aim still
use all eight directions; analog diagonal movement is not restricted. At diagonal
ties, the artwork keeps an adjacent facing to avoid unnecessary pose changes.

![Kaidto in the existing barrio](barrio_player_preview.png)

## 1990s barrio house variations

Four crayon designs share the isometric view and warm palette. Each new source
was created separately. The entrance stays visible on a near-facing wall.

![Nipa, timber, concrete bungalow and amakan houses](house_variants.png)

| House | Visible entrance | Map role | Runtime frame |
| --- | --- | --- | --- |
| Nipa, thatch roof | Left wall | Jun-jun and spare home | 512×512 |
| Teal timber, weathered metal roof | Left wall | Carlo | 512×512 |
| Cream concrete bungalow, red hip roof | Right wall | Maya | 512×512 |
| Woven amakan, green metal roof | Right wall | Player home | 512×512 |

New silhouettes fit within 464×464 pixels inside transparent 512×512 frames.
All four house scenes render at 72% of the original size: roughly 334px tall
for the new designs beside the 84px standing character, rather than 464px.
The texture sources retain their resolution; foundation and shadow polygons,
roof fade triggers, doorways and resident spawns match the reduced display size.
Each native house scene defines its own sprite offset, foundation/shadow polygon
and doorway. Dirt landings and resident starting points follow those entrances.
The base tree near the player home moved with its Taguan interaction point to
leave the right-facing door visible. The coconut palms now use matching crayon artwork.

[Timber doorway](house2_entrance.png) · [Bungalow doorway](house3_entrance.png) ·
[Amakan doorway](house4_entrance.png)

## Playmates and the twins

![Kaidto, Jun-jun, Carlo, Maya and Carla](playmates_lineup.png)

Left to right: Kaidto, bald Jun-jun in mustard/blue, Carlo in cream/blue, Maya
with pigtails in mint/rust, and Carla with a bob and hair clip in blue/cream.
Carlo and Carla are twins; both remain separate companions and Taguan participants.
They share Carlo's home and spawn separately. Carla has her own companion
following position, movement speeds and Tagalog banter.

![Staged in-game lineup with names](playmates_in_game.png)

This review screenshot stages the actual actors together and hides props for
clarity; the normal map keeps its scenery and their home starting positions.

Each NPC has one source sheet (3 columns × 4 rows), 12 normalized transparent
128×128 textures, and eight native idle/walk animations. Bodies are 84px tall,
with foot anchor (64,116) and sprite offset (0,-52), matching Kaidto. The simple
walk loop alternates standing and two stepping poses at 7 fps. Four art facings
use the existing cardinal fallback while navigation stays fully diagonal.
Drawn clothing colors replace the old full-body tints; custom tinting still works.

Walking previews: [front](playmates_walk_south.gif) · [left](playmates_walk_west.gif) ·
[right](playmates_walk_east.gif) · [back](playmates_walk_north.gif).

Original sheets: `assets/raw/crayon/characters/playmates/`. Runtime frames:
`assets/sprites/characters/playmates/crayon/{name}/`. Rebuild frames, SpriteFrames
resources and previews with `python3 tools/art/export_playmates.py` (ImageMagick 7).
Capture the staged lineup with graphical Godot and `-s tools/art/preview_playmates.gd`.

## Crouching and sneaking

Kaidto and all four playmates now have crouch-idle and crouch-walk art in all
four facings. Each separate source sheet provides 12 frames, normalized to a
68px crouched body in a transparent 128×128 frame, with the same (64,116) foot
anchor as standing. Crouch walks alternate idle/step A/idle/step B at 5 fps.

![All five child characters crouching in-game](crouch_in_game.png)

Animated previews: [front](crouch_walk_south.gif) · [left](crouch_walk_west.gif) ·
[right](crouch_walk_east.gif) · [back](crouch_walk_north.gif).

Kaidto keeps free diagonal movement at half walking speed while crouched.
Playmates crouch over the final 80px of their hiding approach and while settled
in cover; a non-sprinting reposition remains crouched. Sprinting from cover
switches to running toward base, restoring standing art. Crouching suppresses
sprint stamina drain and footsteps and uses the shared shorter detection range.
Their foot collision shape stays the same, preserving obstacle clearance.

Sources: `assets/raw/crayon/characters/crouch/`. Runtime frames are in the player's
`crayon/crouch_motion/` and each playmate's `crayon/{name}/crouch/` directory.
Run `python3 tools/art/export_crouch.py` to rebuild crouching frames, animations
and GIFs. The playmate exporter also reapplies these animations after rebuilding
standing art. The earlier individual Kaidto crouch sources remain preserved.
Use graphical Godot with `-s tools/art/preview_crouch.gd` for the staged screenshot.

## Old narra and coconut palms

![Matching crayon tree family](tree_family.png)

The old narra is the central landmark and Taguan base, named **Matandang Narra**.
Its wide crown, weathered branching trunk, surface roots and small yellow blooms
use the same warm brown outlines, olive greens and dry crayon grain as the other
assets. The reference's old-tree silhouette inspired it; the narra has no banyan
hanging roots. It replaces the former central tree rather than adding clutter.

The narra and its Taguan interaction point share (80,100). Its art fits within
480×400 pixels in a 512×448 transparent frame; the three palms use art within
216×320 pixels in 224×352 frames. Sources retain their original resolution.

Only the trunks block movement and cast ground shadows. Canopies fade to 45%
when a character walks behind them, then restore in front. All eight Taguan
bases remain usable by the four playmates.

In-game previews: [narra in front](narra_front.png) · [behind the narra](narra_behind.png) ·
[palm in front](palm_front.png) · [behind the palm](palm_behind.png).
Run graphical Godot with `-s tools/art/preview_trees.gd` to refresh them.

## Rock variations

![Mossy boulder, angular slate stone, rounded river-stone cluster](rock_variants.png)

Three individually generated rocks replace the old atlas art. All use warm
brown crayon outlines and grainy colored-pencil fills. Their transparent game
frames are 96×64; visible bounds fit 88×56 (mossy), 62×60 (angular), and 72×40
(cluster), preserving aspect ratio. They stay below the 84px standing character.
Each scene has its own ground collision and matching flashlight shadow polygon.

The existing western rock uses the mossy boulder; the eastern rock uses the
angular stone. One small cluster sits along the northern clearing. Source PNGs
are preserved in `assets/raw/crayon/environment/props/`; runtime exports are in
`assets/sprites/environment/crayon/props/`.

In-game scale previews: [mossy boulder](rock1_preview.png) ·
[angular stone](rock2_preview.png) · [river-stone cluster](rockcluster_preview.png).
Capture again with the graphical Godot renderer and `-s tools/art/preview_rocks.gd`.

## Front and back placement

Characters and props sort as complete objects at their ground origins. Only
the map and grouping containers enable Y sorting; upward sprite offsets no
longer put a character's head behind the steps when their feet are in front.
NPC and Tanod sprites, rocks and coconut trees also have corrected foot offsets.

![NPC correctly in front of the steps](depth_npc_front.png)

![NPC correctly behind the house](depth_npc_back.png)

The second image holds the roof opaque to verify draw order. During normal
play the roof can fade to keep a character behind it visible. Its overlap shape
follows the roof silhouette to avoid fading for neighbors at other doorways.
An off-duty invisible Tanod no longer triggers prop fading.

## Walking

Down, left, right, up. Four frames per cycle at 7 FPS; sprint scales the same
cycle's playback speed. This is a first animation pass: small hand-drawn changes
between frames remain and can be polished after playtesting.

![Four walking cycles](walking_preview.gif)

## Idle and crouch

Columns: down, left, right, up. Top row: idle. Bottom row: crouch. Ctrl or the
touch crouch button selects the corresponding crouched pose. Crouch movement
currently holds that pose; a dedicated crouch-walk cycle is future polish.

![Idle and crouch poses](character_poses.png)

## Environment samples

Open `scenes/art_preview/crayon_preview.tscn` in Godot 4.7 and press F6. Use WASD
or arrows to move, Shift to run, and Ctrl to crouch. This scene checks color,
scale, perspective and Y sorting; sample props do not have gameplay collisions.

![Environment style preview](environment_preview.png)

| Asset | Export frame | Location under `assets/sprites/` |
| --- | --- | --- |
| Player idle, walk, crouch | 128 × 128 | `characters/player/crayon/` |
| Grass | 256 × 128 | `environment/crayon/terrain/grass_v001.png` |
| Dirt | 256 × 128 | `environment/crayon/terrain/dirt_v001.png` |
| Hiding bush | 208 × 144 | `environment/crayon/props/hiding_bush_v001.png` |
| Base tree | 272 × 384 | `environment/crayon/props/base_tree_v001.png` |
| Nipa house | 512 × 512 | `objects/buildings/crayon/nipa_house_v001.png` |

The crayon base tree and hiding bush now replace the corresponding props across
the barrio. Their existing collision shapes, concealment areas, shadow polygons
and fade triggers are preserved. Sprite offsets align the visible roots and bush
base with their ground positions. Coconut trees still use their existing art.

![Base tree in the barrio](barrio_tree_front.png)

Walking behind the canopy fades the tree; leaving restores its opacity.

![Canopy fades behind the player](barrio_tree_fade.png)

Entering a hiding bush conceals the player and fades the bush. The 150px active
base exclusion rule still applies during Taguan.

![Player concealed in a bush](barrio_bush_hiding.png)

All five houses now reuse the approved nipa-house artwork. Its ground
origin is the front foundation post (texture coordinate 270,465). A diamond
foundation blocks the raised floor, and the entry point sits at the foot of the
visible steps. Home labels, curfew returns and all three resident spawns follow
their entries. The compact layout preserves access to each doorway.

![Player at the home entrance](barrio_nipa_entrance.png)

![House fades when the player walks behind its roof](barrio_nipa_roof_fade.png)

Grass and dirt are installed as an editable native TileMapLayer. A matching flat
underlay closes tiny transparent gaps along the hand-drawn tile edges. Coconut
trees, rocks and NPCs retain their old artwork. House variants, dedicated
crouch-walk animation and terrain transition variants remain later polish.

## Sources and reproduction

- [Original PNG sources](../../../assets/raw/crayon/)
- [All walk frames](walk_frames.png)
- [Export script](../../../tools/art/export_crayon.sh)
- [Credits](../../../assets/CREDITS.md)
- [Ground builder](../../../tools/art/build_barrio_ground.gd)
- [Native depth verification and screenshots](../../../tools/art/verify_world_depth.gd)

The source PNGs and gallery are excluded from Godot imports with `.gdignore`.
Only normalized game textures are imported. Run the export script with
ImageMagick 7 to reproduce textures, pose sheets and the animated GIF. Scene
screenshots are captured from Godot at 1080×720.

Rebuild the starting ground with `godot --headless --path . -s
tools/art/build_barrio_ground.gd`. This regenerates the tile scene; save manual
tile edits separately before rebuilding. Verify rendered depth with
`godot --path . --windowed --resolution 1080x720 --rendering-method gl_compatibility
-s tools/art/verify_world_depth.gd` using a graphical display. It compares opaque
character pixels with and without each of the four house designs, checking both player and NPC in
front and behind, then refreshes the overview and depth screenshots.

## Collision and entrance placement

House steps now block walking before the character enters the artwork. Ground
landings, resident spawns, and dirt tiles follow the adjusted entrances. Tree
roots and house posts align with their sorting origins; canopy/roof fading only
applies to overlapping characters whose feet are behind the prop.

Actual movement-contact previews, generated by `tools/art/preview_footprints.gd`:

| Nipa | Timber | Bungalow | Amakan |
| --- | --- | --- | --- |
| ![Nipa](contact_house.png) | ![Timber](contact_house2.png) | ![Bungalow](contact_house3.png) | ![Amakan](contact_house4.png) |

| Regular tree | Old narra |
| --- | --- |
| ![Tree](contact_treelarge6.png) | ![Narra](contact_treelarge1.png) |

## Complete character frames

Standing NPCs and every crouching character are re-exported from the original
art using complete silhouette bounds rather than equal grid cells. This restores
Jun-jun's north-facing head and removes fragments from neighboring crouch poses.
No artwork was regenerated. Frames remain 128×128 with feet at baseline 116;
standing bodies remain 84px tall and crouching bodies 68px.

Rebuild with `python3 tools/art/export_playmates.py` (ImageMagick required).
The crouch and playmate GIFs above show the corrected frames in all four facings.

## Taguan match flow

The match menu uses the existing handwritten game theme. Native Godot captures:

| Choose round count | Between rounds | Final match results |
| --- | --- | --- |
| ![Setup](taguan_series_setup.png) | ![Next seeker](taguan_series_round.png) | ![Match results](taguan_series_final.png) |

Reproduce with `tools/art/preview_taguan_series.gd` using a graphical renderer.

## Taguan status feedback

The player guidance line stays visible when other events update the chant.
Spotting, capture and rescue have distinct messages; visible NPCs use short
reactions without revealing concealed characters.

| Spotted, still able to escape | Caught | Rescued by Save All |
| --- | --- | --- |
| ![Spotted](taguan_feedback_spotted.png) | ![Caught](taguan_feedback_caught.png) | ![Rescued](taguan_feedback_saved.png) |

Staged native captures: `tools/art/preview_taguan_feedback.gd`.

## Bamboo fence — first prop review

![Bamboo fence beside Kaidto](bamboo_fence_preview.png)

One short bamboo panel in the existing crayon style, running upper-left to
lower-right along the isometric ground. The 160×144 export has a 96×128 visible
silhouette; upright posts are roughly the standing child's height. The near-post
ground anchor is (119,135), with Sprite2D offset (-39,-63).

Reusable scene: `scenes/objects/fences/bamboo_fence.tscn`. Its narrow ground strip
blocks movement and line of sight; the flashlight shadow uses the same footprint.
The preview stages it beside Kaidto without changing the village map. No additional
fence variants or map placements are included in this first asset review.

Rebuild: `bash tools/art/export_bamboo_fence.sh`. Capture with a graphical Godot
renderer: `tools/art/preview_bamboo_fence.gd`.

## Yuko and handheld flashlights

![Matching action buttons](crayon_action_buttons.png)

Yuko uses the same round wooden button style and tactile behavior as the other
controls. The flashlight button matches the blue-gray/tan crayon handheld prop.

![Kaidto holding a flashlight](handheld_flashlight_poses.png)
![Playmates with flashlights](playmate_flashlights.png)

The flashlight is a separate 24×12 sprite, with a small crop of each existing
hand drawn over its handle. Character sheets and body dimensions are preserved.
Grip positions follow the current facing/pose and move down when crouching;
north-facing equipment is partly concealed by the body. The beam starts at the
lens. This preserves existing arm poses rather than adding raised-arm animations.

Source artwork lives in `assets/raw/crayon/ui/` and `assets/raw/crayon/props/`.
Re-export with `bash tools/art/export_action_props.sh`; recreate native previews
with `tools/art/preview_handheld_flashlight.gd`.

## Living barrio environment

See [the living barrio gallery and implementation notes](LIVING_BARRIO.md) for
forest/creek boundaries, warm lighting, light-aware Taguan, and village residents.
