# Kaidto main menu

The title and buttons sit in a centered column on a plain warm background.
Landscape and portrait layouts keep the same full-size touch targets. Short
windows show the title and controls with less spacing.

![Landscape menu](art/crayon/main_menu_landscape.png)
![Settings](art/crayon/main_menu_settings.png)

- **Start Game** opens a fresh barrio visit. If a valid save exists, confirmation
  is required before replacing it. Settings are retained.
- **Continue** is disabled until a valid checkpoint exists. It restores the day,
  time, safe player position and completed Taguan round history. An unfinished
  round restarts at its counting checkpoint, preserving prior rounds. A completed
  round restores its result screen and first-caught next seeker. It is a checkpoint
  system, not a frame-exact snapshot of moving NPCs or an ongoing chase.
- **Settings** saves master/music volume, fullscreen and Gentle effects. The latter
  uses the existing environment preference. Fullscreen is disabled in browser builds.
- **Quit** exits desktop builds. Browser users close their tab instead.

Escape or the Pause button pauses the world. Resume continues the live
session; Save & Main Menu writes the checkpoint and returns to the title screen.
A failed write keeps the player in the paused game. Normal window-close requests
save before exiting. Saves also occur at entry, round boundaries and every 30
seconds during play. Setup/Maiba Taya selection resumes as a barrio visit rather
than resuming a partially displayed selection ritual.

Checkpoint data lives in `user://barrio_checkpoint.cfg`. Writes use a temporary
file and rename, and invalid schema/data cannot overwrite a valid checkpoint.
Preferences use `user://settings.cfg` and the existing `user://environment.cfg`.
The independent Music audio bus covers both menu and village tracks; the menu
loops the supplied Harana at Daybreak at the same quiet base level as gameplay.

## Assets and verification

`MenuStyle`, `MenuSettings` and `main_menu.gd` own the UI. `GameSession` is the
small autoload for navigation, pause and autosave; `WorldCheckpoint` handles data
and restoration. Direct map/test launches do not activate session autosaving.

Run `test/test_main_menu.gd` for menu entry, desktop and portrait layout, settings persistence,
checkpoint validation, save replacement confirmation, pause/return/Continue,
unfinished-round restart, result restoration and next-seeker advancement.
Music, Taguan identification/series and curfew regression suites also pass.
`tools/art/preview_main_menu.gd` renders the landscape, portrait and settings previews.
Physical-device touch and browser persistence still need platform playtesting.
