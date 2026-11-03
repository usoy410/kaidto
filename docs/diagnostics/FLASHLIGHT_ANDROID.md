# Android flashlight investigation — issue #57

Status: **not reproduced on a physical Android device; issue remains open**.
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
