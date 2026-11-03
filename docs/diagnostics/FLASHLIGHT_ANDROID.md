# Android flashlight investigation — issue #57

Status: **shadowed rendering failure confirmed by the tablet probe; normal-village fallback verification pending. Issue remains open.**
User confirmed Lenovo Tab M11 on Android 14. The button stays highlighted and
the held item stays visible while the beam fails, even without joystick input.
The exact installed APK commit remains unconfirmed.
Baseline is main at `4210305` (merged #56). No input/rendering root cause is claimed.

## Reproducible checks

`test/test_flashlight_touch.gd` sends actual `InputEventScreenTouch` events through
`Input.parse_input_event`, with the project's mouse emulation settings. It checks
180 taps: 30 stationary and 30 with another finger on the joystick, at 06:06,
12:00 and 20:00, cycling crouched/standing poses and all eight facing directions.
It verifies one transition per tap, held-item agreement, joystick ownership,
release-outside cancellation, counting lock and unlock. This is desktop synthetic
input delivery, not proof of Android OS event delivery. It passes on this branch.

`tools/diagnostics/check_flashlight_render.gd` runs the real Compatibility renderer,
with village lighting updates active and a controlled gray ground patch away from
occluders. It samples beam pixels at frames 1, 30 and 89, checks OFF restoration,
and saves dawn/noon/night ON/OFF screenshots under `build/logs`. Before and after
the cache change, normalized pixel brightness increases by about 0.157 at dawn/noon
and 0.158 at night and stays stable. Linux llvmpipe is the renderer used locally.
The APK workflow runs this graphical check with Xvfb and retains its screenshots.
This isolates persistence; it does not validate phone GPUs or every house occluder.

## Measured CPU improvement

`tools/diagnostics/profile_lighting.gd` warms each operation 100 times and samples
500 calls in the actual village (751 baseline nodes, 14 fixed lights). Local
headless Godot 4.7, sequential runs on the same cloud host, microseconds:

| Operation | Before median / p95 | After median / p95 |
| --- | ---: | ---: |
| Lighting update at 06:06 | 171 / 388 | 47 / 114 |
| Lighting update at 12:00 | 176 / 443 | 48 / 108 |
| Lighting update at 20:00 | 170 / 432 | 47 / 118 |
| Shadow budget | 147 / 245 | 39 / 91 |
| Held prop sync | 2 / 3 | 2 / 3 |

The cache replaces repeated recursive light-node searches in render/shadow
budgeting. SceneTree light additions/removals invalidate it; enabled/visible
states and distance ordering are still evaluated live. Blackout and exposure
rules are unchanged. The persistence suite tests dynamic registration/removal.
The standalone uncached budget API remains available for isolated callers/tests.

These are CPU microbenchmarks, not frame-time/FPS or Android GPU measurements.
The roughly 0.12 ms saved per typical lighting update does not explain severe
whole-game lag on its own. No 30 FPS device target is claimed as achieved.

## Next device evidence

Use the APK artifact built for this PR; its adjacent `build-info.txt` identifies
the exact commit. Record phone model, Android 14 build, Gentle effects setting,
resolution and whether screen recording is active. Repeat joystick-plus-flashlight
at dawn and night, including crouch walking. Compare with recording off and report
whether the button highlights, held item and beam each stay on. Physical input/GPU
profiling and a before/after phone recording remain required before closing #57.

## On-device graphics comparison

Debug APKs now expose **Main menu → Settings → Flashlight graphics test**.
Tap **Run test** and wait about five seconds, then use **Copy report** or send a
screenshot. The report identifies the model, OS, graphics adapter, Godot version
and CI source commit embedded into `application/config/version`.

The left beam has no shadows, the center beam uses the game's PCF5 shadows with
an occluder, and the right image is a plain texture reference. The test measures
pixel brightness OFF versus ON after two seconds, first with two lights alone,
then with twelve extra low-energy lights (14 total, matching the village cap).
Zero or very small brightness gains distinguish actual missing light output from
an input/state issue. Both lamps remain on at completion for visual inspection.
This isolated comparison does not reproduce village occlusion, animation or all
GPU load; a passing result does not close the mobile bug. Results are copied only
when requested; the tool does not send any device information automatically.

Godot 4.7 GLES3 source sets `max_lights_per_item` to 16 for both desktop and mobile
(`drivers/gles3/rasterizer_canvas_gles3.h`). No new mobile limit override is made.
The test is for collecting device evidence before changing rendering behavior.

## Confirmed Tab M11 shadow failure and automatic fallback

The user supplied this result from build `debug-ea3e067c683c`, model TB330XU,
Mali-G52 MC2, OS build `35.TB330XU_ROW_OPEN_USER_V5_V_ZUI_17.0.549_ST_261016`:
plain brightness gain **0.1595**, PCF5 gain **0.0000**, with both isolated and
crowded lights. Both lamps remained ON. Probe FPS was 45 (not gameplay FPS).
This confirms failed shadowed rendering on that device; it does not identify
whether hard shadows work or establish a driver-specific technical root cause.

Android Mali-G52 devices now run a six-frame offscreen pixel calibration at
startup. It measures plain, PCF5 and hard-shadow beams, including a sample behind
an occluder. It selects PCF5 when both beam and occlusion work, otherwise hard
shadows, otherwise the working unshadowed path. The menu remains available while
calibrating; entering the village waits for the result. The test is repeated each
launch so a driver update cannot leave a stale persisted compatibility choice.
Other GPU/platform combinations retain the existing defaults.

The shared policy controls player/NPC beam initialization and every village
shadow-budget update, preventing the budget from restoring a broken shadow path.
It never changes power, held-item state, counting locks, raycast sight, collision
or fixed-light exposure. **If neither shadow mode works, visual light can spill
through obstacles; physics-based hiding and identification still respect walls.**
The graphics report includes the selected mode and its measured gains. Keep #57
open until the new APK is verified in the actual village on the tablet; the
separate severe-gameplay-lag report also remains unresolved.
