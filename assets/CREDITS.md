# Asset credits

## Fonts

**Patrick Hand Regular** — Patrick Wagesreiter, copyright 2010–2012.
Licensed under the SIL Open Font License 1.1; see [PatrickHand-OFL.txt](fonts/PatrickHand-OFL.txt).
Source: [Google Fonts / Patrick Hand](https://github.com/google/fonts/tree/main/ofl/patrickhand).
Used for the default UI font, HUD clock, notifications, and keyboard hints.
The original font file is distributed without modification.

## Crayon artwork

Kaidto's crayon character and environment samples were generated with OpenAI
image generation, using the project owner's supplied visual guide and approved
front idle pose as references. The owner explicitly authorized AI-assisted art.
Sources are preserved under `assets/raw/crayon/`. Run
`bash tools/art/export_crayon.sh` with ImageMagick 7 to generate the legacy
exports and contact sheets in `build/legacy-crayon/`. Open the
[art preview scene](../scenes/art_preview/crayon_preview.tscn) to see the current
in-game artwork.
This credit applies only to the new crayon directories, not the legacy artwork.

Lino’s four-direction sprite sheet adapts Carlo’s walk frames with a green
shirt, ochre shorts, and an orange headband.

## Rounded character artwork

The active character art uses smooth irregular heads and tapered bodies with up
to three flat colors per character, plus antialiasing at the edges. Kaidto’s
colors and silhouette follow the supplied reference. Pose, hair, and clothing
color distinguish the cast at the existing gameplay scale. Movement uses an
anchored lean and squash. Crouching lowers the silhouette.

The replacement frames, movement cues, and choice tokens are project artwork
drawn from curves in
[export_rounded_characters.py](../tools/art/export_rounded_characters.py).
OpenAI ImageGen supplied a concept study from the user’s reference and edited
the existing title illustration to make room for the new cast. The three action
buttons reuse the project’s crayon flashlight button frame. The
[manifest](rounded-character-manifest.json) records the shipped textures and
their sources.

Run `python tools/art/export_rounded_characters.py` with Pillow and
`rsvg-convert` to render the live sprites and icons. The older character
exporters reconstruct the previous crayon sprites from archived sources.
