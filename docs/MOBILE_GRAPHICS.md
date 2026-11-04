# Mobile graphics and off-screen activity

Choose **Main menu → Settings → Graphics** before entering the barrio. Preferences
persist across launches. Mobile defaults to Balanced; desktop defaults to Quality.
The original crayon textures are retained.

| Preset | World resolution | World pixels vs native | Maximum shadow lights | Distant ambient updates |
| --- | ---: | ---: | ---: | ---: |
| Performance | 60% | 36% | 1 | 4 Hz |
| Balanced | 75% | 56.25% | 2 | about 6.7 Hz |
| Quality | 100% | 100% | 4 | 10 Hz |

At 1920×1200, world buffers are 1152×720, 1440×900 and 1920×1200 respectively.
The HUD, text and touch controls still render at the window's full resolution.
The reduced pixel counts are verified; a device FPS improvement is not yet measured.
Gentle effects may lower the shadow limit further, and the Mali-G52 compatibility
policy always takes precedence over the selected graphics preset.

## What changes during play

- Only the player fades overlapping roofs/canopies. NPCs, chickens and the Tanod
  cannot keep scenery transparent or expose another participant's hiding place.
- Off-screen character animations and held-prop visual updates pause with a margin
  around the camera, then resume when nearby. Cosmetic contact shadows update at
  10 Hz, skip off-screen updates, and leaves stop emitting outside the camera area.
  Performance also disables foliage sway and falling leaves.
- Distant ambient residents/chickens update less frequently using accumulated
  elapsed time and swept collision queries. Uninvited idle playmates make wandering
  decisions less frequently; invited friends and active round behavior stay responsive.
- Active Taguan navigation, sight, catching, timers, footsteps/hearing and world
  collision remain active regardless of whether a participant is on screen.
- Fixed light pools outside the camera's padded influence area are culled; nearby
  beam shadows get priority. Gameplay exposure continues to use the same stable
  world/light rules.

The map remains loaded. This avoids stopping off-screen matches or changing save
paths. Streaming map sections is a later option if measurements show a memory or
world-size bottleneck.

## Rendering and validation

`WorldPresentation` owns a separate World2D/SubViewport for the village and
composites its texture through a SubViewportContainer. CanvasLayer HUDs target the
root window while keeping their scene paths and logical coordinate system. The
container forwards input even while paused; only the pause UI remains active.
Sound cues stay in the world viewport. CanvasLayers restore their original target
before exiting to avoid Godot 4.7 parent-order disconnect errors.

`GraphicsProfile` owns preset limits and camera-margin checks. Direct map/editor
launches keep their usual activity behavior; menu-launched sessions enable the
adaptive activity policy. `GamePreferences` stores the selected profile.

`test_mobile_presentation` covers saved preferences, exact buffer sizes, separate
world canvases, full-resolution HUDs, second-finger flashlight input, pause/resume,
portrait hold/release coordinates at every preset, off-screen animation wake-up,
elapsed-time ambient updates, active participant physics, and sound-cue ownership.
The occlusion suite now requires player-only fading. Main-menu checkpoints,
resident motion and multi-round navigation are also regression checks.

`tools/art/preview_mobile_graphics.gd` captures native 1920×1200 preset comparisons
and Settings under `build/logs/mobile`. APK CI retains those images with diagnostic
logs. On the Tab M11, compare the same 60-second village walk for each preset,
without recording first, then with recording. Keep time of day, flashlight state
and Gentle effects constant. Report sustained responsiveness and stutter separately;
no claim of a stable 30 FPS is made without that device measurement.
