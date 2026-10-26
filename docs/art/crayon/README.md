# Kaidto crayon asset gallery

The first crayon art set: a four-facing player with idle, walk and crouch poses,
plus five environment samples. All sprites have transparent backgrounds. Sources
and game exports are stored separately, with versioned names.

## In the game

Kaidto uses the new artwork in the barrio map. Movement and flashlight aim still
use all eight directions; analog diagonal movement is not restricted. At diagonal
ties, the artwork keeps an adjacent facing to avoid unnecessary pose changes.

![Kaidto in the existing barrio](barrio_player_preview.png)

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

The nipa house now appears as Jun-jun's home and the player's home. Its ground
origin is the front foundation post (texture coordinate 270,465). A diamond
foundation blocks the raised floor, and the entry point sits at the foot of the
visible steps. The home label, curfew return point and Jun-jun's spawn follow
that entry. The two map instances were repositioned to preserve their former
foundation centers while correcting the old offset origin.

![Player at the home entrance](barrio_nipa_entrance.png)

![House fades when the player walks behind its roof](barrio_nipa_roof_fade.png)

Grass and dirt remain samples. The existing terrain uses 920×460 cells;
production adoption needs terrain transitions and placement review. Other house
types, coconut trees and NPCs retain their existing art. No NPC variations,
extra houses, UI art, or audio were part of this first sample set.

## Sources and reproduction

- [Original PNG sources](../../../assets/raw/crayon/)
- [All walk frames](walk_frames.png)
- [Export script](../../../tools/art/export_crayon.sh)
- [Credits](../../../assets/CREDITS.md)

The source PNGs and gallery are excluded from Godot imports with `.gdignore`.
Only normalized game textures are imported. Run the export script with
ImageMagick 7 to reproduce textures, pose sheets and the animated GIF. Scene
screenshots are captured from Godot at 1080×720.
