# Kaidto

View the [crayon asset gallery](docs/art/crayon/README.md) for Kaidto's four-facing
idle, walk and crouch artwork, an animated preview, and environment samples.
Free diagonal movement remains supported. Open
`scenes/art_preview/crayon_preview.tscn` and press F6 for the art preview.
The main barrio now uses a compact 256×128-tile crayon ground layout with
ground-based depth sorting for characters, houses and props.

---

## 📁 Project Architecture & Directory Structure

The project follows the official Godot 4 best practices and GDQuest modular design standards, providing a clean separation between art assets, scenes, scripts, and source materials.

```
res://
├── assets/
│   ├── fonts/                            # Pixelated typography (pixelated.ttf)
│   ├── raw/                              # Source & unimported artwork (e.g., .aseprite, master PSDs)
│   │   └── test_isometric_ground.aseprite
│   ├── sprites/                          # In-game textures & sprites
│   │   ├── characters/
│   │   │   └── player/                   # 8-directional player character spritesheets
│   │   │       └── character_1_idle_spritesheet.png
│   │   ├── environment/                  # World terrain and nature tilesets
│   │   │   ├── terrain/                  # Ground tiles (grass, dirt, isometric tiles)
│   │   │   └── tilesets/                 # Prop and environment tilesets (tilesets1.png)
│   │   └── objects/                      # World structure sprites
│   │       └── buildings/                # Houses & sari-sari stores (house1.png, house2.png)
│   └── ui/                               # Authentic barrio analog clock and button components
│       ├── clock_frame.png               # 24h Sun/Moon wooden dial frame with parchment box
│       ├── clock_hand.png                # Carved wooden clock hand with concentric hub
│       ├── disabled-ui.png               # Action button disabled states
│       └── enabled-ui.png                # Action button enabled states
├── scenes/
│   ├── common/                           # Shared engine utilities & math
│   │   ├── direction_8.gd                # 8-way directional mathematics & animation prefixes
│   │   └── node_utils.gd                 # Resilient tree node discovery (Player, DayNightCycle)
│   ├── characters/
│   │   ├── common/                       # Shared character resources
│   │   │   └── character_1_sprite_frames.tres # Shared 8-direction walk/idle SpriteFrames
│   │   ├── npc/                          # Modulated barrio playmates & NPCs
│   │   │   ├── components/               # Specialized NPC sub-components (<150 lines each)
│   │   │   │   ├── playmate_steering_navigator.gd  # Dynamic state steering (Wander, Follow, Flee) & kinematics
│   │   │   │   ├── playmate_obstacle_avoider.gd    # Whisker radar coordinator & anti-stuck watchdog
│   │   │   │   ├── whisker_radar.gd                # 11-beam multi-whisker array & lateral radar beams
│   │   │   │   ├── context_steerer.gd              # Context steering Interest & Danger map resolution
│   │   │   │   ├── playmate_itinerary_planner.gd   # Purposive waypoint itineraries & non-reversing tour circuits
│   │   │   │   ├── playmate_archetype_director.gd  # Personality archetypes, CanvasItem tinting & nametags
│   │   │   │   ├── playmate_interactor.gd          # Proximity [E] prompts, Tagalog invitations & dialogue
│   │   │   │   ├── playmate_wander_controller.gd   # Purposive itinerary travel, arrival dwell pauses & companion follow
│   │   │   │   ├── playmate_kid_behavior.gd        # Peer separation, authentic idle fidgeting & dialogue
│   │   │   │   ├── seeker_vision_cone.gd           # 85° FOV, LoS raycasting & bush stealth detection
│   │   │   │   └── seeker_vision_cone.tscn
│   │   │   ├── playmate.gd               # Modular CharacterBody2D coordinator
│   │   │   └── playmate.tscn             # CharacterBody2D with dynamic CanvasItem modulate
│   │   └── player/                       # Player character scene & modular controller
│   │       ├── components/               # Dedicated player sub-components (<150 lines each)
│   │       │   ├── player_movement_controller.gd # Kinematics, acceleration, touch input & 8-way facing buffers
│   │       │   ├── player_animator.gd            # Directional animation resolution & speed scaling
│   │       │   ├── player_interaction_handler.gd # Input event dispatching, interactions & skill hooks
│   │       │   ├── flashlight_controller.gd      # Flashlight aiming, rotation & shadow controller
│   │       │   └── day_night_light_adapter.gd    # Auto ground circle light & figure glow adapter
│   │       ├── player.gd                 # Lightweight kinematic coordinator
│   │       └── player.tscn
│   ├── objects/                          # Modular Y-sorted interactive world props
│   │   ├── bushes/                       # Hiding bushes with Taguan stealth fade
│   │   │   ├── hiding_bush.gd
│   │   │   └── hiding_bush.tscn
│   │   ├── common/                       # Shared object utility components
│   │   │   ├── ground_occluder_2d.gd     # Procedural 360° light occluder generator
│   │   │   └── prop_occlusion_area_2d.gd # Dynamic opacity fading for occluding props
│   │   ├── house/                        # Bahay Kubo with foundation collision & roof Y-sort
│   │   │   ├── house.gd
│   │   │   ├── house.tscn
│   │   │   └── house_nipa.tscn
│   │   ├── rocks/                        # Rock obstacles with ground base collision
│   │   │   ├── rock.gd
│   │   │   └── rock.tscn
│   │   ├── taguan/                       # Taguan minigame interactive elements
│   │   │   ├── taguan_base_spot.gd       # Dynamic base tree selection & Save! interaction
│   │   │   └── taguan_base_spot.tscn     # Area2D with procedural chalk ring & prompt badge
│   │   └── trees/                        # Canopy trees with trunk collision & Y-sort
│   │       ├── coconut_tree.tscn
│   │       ├── tree_large.gd
│   │       └── tree_large.tscn
│   ├── minigames/                        # Authentic Filipino traditional street games
│   │   └── taguan/                       # Taguan (Hide & Seek) minigame system
│   │       ├── components/               # Specialized Taguan match sub-components (<150 lines each)
│   │       │   ├── taguan_chant_director.gd    # 15s rhythmic chant cadence & boundary enforcement
│   │       │   ├── taguan_hiding_planner.gd    # Hider dispersion, rear-prop cover planning & panic triggers
│   │       │   ├── taguan_roster_manager.gd    # Hider roster, Save All rule & sideline positions
│   │       │   └── taguan_seeker_ai.gd         # Seeker patrol sweeps, stealth spotting & sneaking
│   │       ├── maiba_taya_logic.gd       # Pure Filipino palm-reveal elimination game logic
│   │       ├── maiba_taya_circle_scene.gd # Radial hand arrangement & flip animation scene
│   │       ├── maiba_taya_hud.gd         # Traditional palm selection UI
│   │       ├── taguan_hud.gd             # Timer and chant display HUD
│   │       ├── taguan_match_coordinator.gd # Match coordinator & game state orchestrator
│   │       └── taguan_match_coordinator.tscn
│   ├── effects/                          # Atmospheric visual effects & spatial cues
│   │   ├── footstep_cue.gd               # Dynamic directional footprint marker (<150 lines)
│   │   └── footstep_spawner.gd           # Distance-stride accumulator & cue spawner (<150 lines)
│   ├── ui/
│   │   ├── common/                       # Reusable UI widgets
│   │   │   └── action_button.gd          # Tactile button with press scale & bounce animation
│   │   ├── action_buttons/               # Tactile action button cluster (Flashlight, Run, Interact)
│   │   │   ├── action_buttons.gd         # Cluster coordinator & Player signal synchronization
│   │   │   └── action_buttons.tscn       # Ergonomic bottom-right HUD layout
│   │   ├── fast_forward_button/          # 4x fast-forward time testing button
│   │   │   ├── fast_forward_button.gd
│   │   │   └── fast_forward_button.tscn
│   │   ├── hud/                          # Retro barrio HUD widgets
│   │   │   ├── analog_clock.gd           # Modular 24h/12h analog clock controller & hand rotation
│   │   │   ├── notification_popup.gd     # Slide-down hanging wooden notification signboard
│   │   │   ├── vignette_overlay.gd       # Perimeter blackening screen vignette controller
│   │   │   ├── vignette.gdshader         # CanvasItem radial darkness shader
│   │   │   ├── day_night_hud.gd          # HUD coordinator (< 150 lines)
│   │   │   └── day_night_hud.tscn
│   │   └── movement_controller/          # Virtual joystick & 4-way D-Pad HUD
│   │       ├── movement_controller.gd
│   │       ├── movement_arrow.gd
│   │       ├── joystick_input_bridge.gd
│   │       └── movement_controller.tscn
│   └── world/
│       ├── barrio_map/                   # Isometric level maps
│       │   └── barrio_map.tscn
│       └── day_night_cycle/              # Atmospheric lighting & curfew manager
│           ├── components/               # Specialized day/night sub-components (<150 lines each)
│           │   ├── atmosphere_modulator.gd         # 24h Philippine lighting palette & color math
│           │   ├── curfew_director.gd              # TimePeriod enum, Angelus curfew & nocturnal states
│           │   ├── day_night_time_keeper.gd        # Continuous time advancement, rollover & clock ticks
│           │   └── day_night_transition_controller.gd # Smooth tween animations for day/night time-lapse
│           ├── day_night_cycle.gd        # Modular CanvasModulate coordinator
│           └── day_night_cycle.tscn
├── test/                                 # Automated headless verification suite
├── icon.svg                              # Project logo
└── project.godot                         # Godot engine project configuration
```

---

## 🎮 Controls

The player controller supports both keyboard layouts and gamepad controllers out of the box:

| Action | Primary Key (WASD) | Secondary Key (Arrows) | Gamepad / Touch UI |
| :--- | :--- | :--- | :--- |
| **Move Up** | <kbd>W</kbd> | <kbd>↑</kbd> | D-Pad Up / Left Stick Up |
| **Move Down** | <kbd>S</kbd> | <kbd>↓</kbd> | D-Pad Down / Left Stick Down |
| **Move Left** | <kbd>A</kbd> | <kbd>←</kbd> | D-Pad Left / Left Stick Left |
| **Move Right** | <kbd>D</kbd> | <kbd>→</kbd> | D-Pad Right / Left Stick Right |
| **Interact** | <kbd>E</kbd> | <kbd>Space</kbd> | Button A (Cross) / UI Interact Button |
| **Toggle Running Mode** | <kbd>Shift</kbd> | — | Button B / Left Stick / UI Run Button |
| **Toggle Crouch** | <kbd>Ctrl</kbd> | — | Yuko touch button |
| **Toggle Flashlight** | <kbd>F</kbd> | — | Button Y / Button X / UI Flashlight Button |
| **Advance Time (+1 Hour)** | <kbd>T</kbd> | — | — |
| **Jump to Curfew Eve (5:55 PM)** | <kbd>C</kbd> | — | — |
| **Jump to Night (9:00 PM)** | <kbd>N</kbd> | — | — |
| **Pause / Resume Clock** | <kbd>P</kbd> | — | — |

---

## ⚙️ Player Controller Features (`player.gd`)

The `Player` character (`CharacterBody2D`) is powered by [`player.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/player/player.gd):

- **Top-Down 2D Physics**: Completely eliminates gravity and platformer jump mechanics in favor of smooth ground-plane movement.
- **Full 8-Directional Movement & Facing**: Inputs are resolved into 8 equal 45-degree angular sectors (East, South-East, South, South-West, West, North-West, North, North-East), preserving diagonal orientation when moving and idling.
- **Toggleable Running Mode**: Pressing <kbd>Shift</kbd> or Gamepad <kbd>B</kbd> toggles running mode on/off (`is_running`). While active, movement accelerates to `sprint_speed` (200.0 px/s) and sprite animations dynamically scale up to prevent foot sliding.
- **Normalized Vector Movement**: Standard `Input.get_vector` normalizes diagonal input with built-in circular deadzone handling to prevent diagonal speed exploitation.
- **Inertia & Smooth Game Feel**: Movement features acceleration and friction curves via `Vector2.move_toward`, providing satisfying responsiveness without abrupt visual snapping.
- **Missing Asset Resilient Animation State Machine**: Dynamically searches for 8-way directional animations (`east_south_walk`, `south_east_walk`, etc.). If diagonal walk animations are still pending import, it falls back seamlessly to cardinal walk or diagonal idle without logging runtime errors.
- **Camera Follow**: Equipped with a smoothed [`Camera2D`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/player/player.tscn) child node that glides along with the character.
- **Optional Isometric Projection**: An inspector toggle (`isometric_controls`) allows switching between intuitive screen-space movement (W = Up) and 2:1 isometric tile alignment.
- **Optional 8-Way Snapping**: An inspector toggle (`snap_to_8_directions`) constrains continuous analog stick input to the 8 standard angles.
- **Diagonal Stop & Release Preservation**: Intelligent release buffering (`diagonal_buffer_time`) and stop-grace detection ensure that when releasing diagonal movement (WASD or analog stick), the character reliably stops in the intended diagonal idle stance rather than snapping cardinal due to asynchronous finger release.
- **2D Lighting & Nocturnal Flashlight System**:
  - **Authentic Night Lighting & Colors**: Flashlight beam (`$flashlight`) is tuned to a realistic warm nocturnal halogen/LED beam (`Color(1.0, 0.94, 0.78, 1.0)`) instead of cold artificial blue, with a matching soft ambient ground circle light (`$PointLight2D`, `Color(0.98, 0.94, 0.82, 0.85)`).
  - **Natural Depth Layering (Below Player)**: The flashlight and ground circle light have `z_index = -1` and `show_behind_parent = true`. When the player faces Up (North), the flashlight beam projects forward into the darkness while the player's head and body cleanly render in front, eliminating awkward light overlapping.
  - **Light Cull Mask Isolation (Layer 1 vs Layer 2)**: The world terrain, trees, and props receive light on Light Mask Layer 1 (`range_item_cull_mask = 1`). The player's sprite is placed on Light Mask Layer 2 (`light_mask = 2`), preventing the flashlight beam and foot light from washing out the character sprite.
  - **Player Figure Visibility in Pitch Darkness**: A dedicated ambient figure glow node (`$PlayerGlow`, `range_item_cull_mask = 2`) softly illuminates the player sprite, making the player's silhouette and figure pop out even under 100% dark `CanvasModulate` (`Color(0, 0, 0, 1)`).
  - **Toggleable Flashlight (<kbd>F</kbd>)**: Flashlight is toggleable with the <kbd>F</kbd> key or Gamepad <kbd>Y</kbd>/<kbd>X</kbd>. Starts unlit by default in the morning/afternoon, allowing players to turn it on when needed.
  - **Automated Day/Night Ground Circle Light**: The ground light circle (`$PointLight2D`) automatically integrates with [`day_night_cycle.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/day_night_cycle/day_night_cycle.gd). It is automatically hidden during morning and daytime hours, and automatically smoothly fades in when night falls (18:00 curfew darkness to 06:00 dawn).
  - **8-Directional Beam Aiming**: The flashlight beam pivots around the character's hand/torso and smoothly rotates (`lerp_angle`) to illuminate the direction the player is facing.
  - **Dynamic 2D Shadows & Stealth Occlusion**: The flashlight casts dynamic 2D shadows (`shadow_enabled = true`, `PointLight2D.SHADOW_FILTER_PCF5`, `shadow_filter_smooth = 2.0`) behind solid obstacles (trees, rocks, houses). Shadows project naturally across the ground, creating dark hiding zones for traditional *Taguan* (hide-and-seek) gameplay where hiders can evade the seeker's (*taya*) gaze.

### Inspector Configuration

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `speed` | `float` | `120.0` | Normal walking speed in pixels per second. |
| `acceleration` | `float` | `900.0` | Rate of acceleration when speeding up or turning. |
| `friction` | `float` | `1200.0` | Rate of deceleration when releasing movement keys. |
| `sprint_speed` | `float` | `200.0` | Movement speed while running mode is toggled on. |
| `is_running` | `bool` | `false` | Whether running mode is toggled on (via <kbd>Shift</kbd>). |
| `diagonal_buffer_time` | `float` | `0.12` | Buffer window (seconds) to preserve diagonal facing when releasing movement keys. |
| `snap_to_8_directions` | `bool` | `false` | When true, snaps analog stick movement vector to 8 discrete angles. |
| `isometric_controls` | `bool` | `false` | When true, aligns input vector to 2:1 isometric ground grid. |
| `flashlight_equipped` | `bool` | `true` | Whether the flashlight is equipped in the player's inventory/hands. |
| `flashlight_on` | `bool` | `false` | Whether the flashlight beam is illuminated (toggled with <kbd>F</kbd>). |
| `flashlight_color` | `Color` | `Color(1, 0.94, 0.78, 1)` | Realistic nocturnal flashlight beam color tint. |
| `flashlight_shadow_enabled` | `bool` | `true` | Whether the flashlight casts dynamic 2D shadows behind obstacles. |
| `flashlight_shadow_smooth` | `float` | `2.0` | Soft shadow blur factor (PCF5) for nocturnal penumbra. |
| `smooth_flashlight_rotation` | `bool` | `true` | When true, smoothly sweeps the beam cone towards the facing direction. |
| `flashlight_rotation_speed` | `float` | `18.0` | Angular interpolation speed for the flashlight beam. |
| `auto_circle_light` | `bool` | `true` | Automatically hides circle light in morning and shows at night. |
| `circle_light_enabled` | `bool` | `false` | Current visibility state of the ambient ground circle light. |
| `circle_light_energy` | `float` | `0.8` | Energy intensity of the ground circle light when illuminated at night. |
| `circle_light_color` | `Color` | `Color(0.98, 0.94, 0.82, 0.85)` | Color tint for the ground circle light around player's feet. |
| `player_glow_enabled` | `bool` | `true` | Whether the player figure glow is active in pitch darkness. |
| `player_glow_energy` | `float` | `0.45` | Energy intensity for the player figure glow. |
| `player_glow_color` | `Color` | `Color(0.90, 0.92, 0.96, 1)` | Color tint for the player figure glow. |


---

## 🌳 Modular Objects & 2.5D Y-Sort Depth System

Project Kaidto utilizes Godot 4's 2D Y-Sorting engine to achieve natural depth perception in top-down / isometric view:

- **Ground vs Entities Layering**: Flat terrain (`isometric_base`, `flat_layer_ground`) is drawn at `z_index <= 0` with `y_sort_enabled = false`, guaranteeing ground textures always stay underneath.
- **Normalized Entity Z-Index**: All physical world entities (`Player`, `House`, `TreeLarge`, `HidingBush`, `Rock`) are positioned at `z_index = 1` under a `y_sort_enabled = true` parent.
- **Base Ground Contact Alignment**:
  - The player's origin `(0, 0)` is aligned with the character's feet.
  - The house origin is placed at the foundation contact line; collision blocks only the foundation so the player can walk behind the roof and be visually layered behind it.
  - Trees have collision only at the trunk, allowing the player to walk behind the canopy.
- **Ground-Level Light Occluders (`LightOccluder2D`)**:
  - `TreeLarge`, `CoconutTree`, `Rock`, `HidingBush`, and `House` (including `House_Nipa`) feature dedicated `LightOccluder2D` nodes strictly contoured to their ground base footprints (trunk, rock base, foliage footprint, or foundation).
  - Crucially, tree occluders avoid the elevated foliage canopy, ensuring flashlight shadows stretch naturally along the ground without cutting through or occluding treetops.
  - Bushes and houses cast solid shadows across the ground behind them, serving as primary hiding zones for *Taguan*.
- **Adding New Props With Automatic Shadows (`scenes/objects/common/ground_occluder_2d.gd`)**:
  - For any new tree, rock, building, crate, or fence asset, simply add a `LightOccluder2D` node and attach the [`GroundOccluder2D`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/objects/common/ground_occluder_2d.gd) script.
  - It automatically detects the obstacle's `CollisionShape2D` (supporting `CapsuleShape2D`, `CircleShape2D`, `RectangleShape2D`, and `ConvexPolygonShape2D`) and generates a matching ground-level `OccluderPolygon2D` with 360-degree culling disabled (`CULL_DISABLED`), eliminating manual vertex plotting.
- **Taguan (Hide & Seek) Stealth Bushes (`hiding_bush.gd`)**:
  - Functions as an interactive concealment zone (`Area2D`).
  - Smoothly interpolates opacity to `0.65` on entry so the player can see their position while remaining concealed, and emits `player_hidden(bool)` for seeker AI.
- **Dynamic Prop Occlusion Opacity Fading (`prop_occlusion_area_2d.gd`)**:
  - Addresses visibility behind tall props like trees (`TreeLarge`) and houses (`House`, `HouseNipa`).
  - When the player or any tracked character walks behind the upper occluding zone (tree canopy or house roof/walls), the reusable `PropOcclusionArea2D` component triggers and smoothly fades the sprite's opacity to `0.45` via a fast `Tween` (0.15s duration, `Tween.TRANS_SINE`).
  - Tracks multiple simultaneous characters: the prop stays faded until all characters exit the upper occluding zone, at which point it smoothly restores full `1.0` opacity.
  - Automatically handles unexpected character despawns / scene removals cleanly without getting stuck in semi-transparent state.
  - Automated headless test suite in `test/test_prop_occlusion_fade.gd` verifies opacity tweening on entry/exit across `TreeLarge`, `House`, and `HouseNipa`.
- **TileSet Scene Collection**: `TileSet_w1d0y` includes a `TileSetScenesCollectionSource` containing the modular scenes, enabling level designers to paint trees, bushes, and rocks directly onto the map using the TileMap editor.
- **Forest Perimeter & River Depth Sorting (`scenes/world/environment/barrio_border.tscn`)**:
  - The border environment is authored as a dedicated subscene containing editable `Sprite2D` trees, an editable `Polygon2D` water creek with animated shaders, and a cleared forest trail.
  - **Unified Recursive Y-Sorting**:
    - Border forest trees and creek scatter (`ForestSprites`) are placed under `Props` with `y_sort_enabled = true` and `z_index = 0` (matching the village props layer). This allows Godot's 2D renderer to dynamically and recursively sort all village and forest trees by vertical position, ensuring foreground southern trees smoothly render in front of village trees like `TreeLarge6` while northern trees sit naturally behind northern houses.
    - Ground underlay, decorative forest tilemap floor, earth banks, and creek water are placed in `BarrioBorder` at `z_index = -2` to stay firmly beneath all sorted world entities.
- **Live In-Editor Previews (`@tool` WYSIWYG)**:
  - `VillagePaths`, `BarrioLighting`, and `BarrioBorder` are active `@tool` scripts, rendering the textured dirt ribbon paths, wooden street lamps, and boundary forest live in the Godot 2D scene editor while cleanly isolating runtime-only HUD elements.
  - Wooden street lamps (`lane_pole_v001.png`) feature physical ground collisions on Layer 1 with raycast exclusion so fixed fixtures block actors without self-occluding light emission.

---

## ☀️ Day & Night Cycle & Barrio Curfew System (`day_night_cycle.gd`)

Adapted from 2D lighting references and transformed into a culturally authentic Philippine barrio time and curfew engine:

- **Concept & Daily Life Flow**:
  - In 1990s/early 2000s rural Philippines, neighborhood street games (*Laro ng Lahi*) begin in the early afternoon at **1:00 PM (13:00)**.
  - As afternoon progresses, golden hour arrives at **4:30 PM (*Dapit-hapon*)**, casting warm amber and fiery orange rays across nipa huts and dirt paths.
  - At **6:00 PM sharp (18:00)**, the church bells ring for the **Angelus (*Orasyon*)**. Curfew begins immediately, warning children to run home for dinner and family prayer.
  - Roving **Barangay Tanod** night patrols begin after dusk in the deep blue night (**20:30 - 05:00**), making player stealth, flashlight management, and hiding bushes critical.
- **Calibrated Atmospheric Palette**:
  - `DayNightCycle` inherits `CanvasModulate` to cast smooth ambient color across all 2D layers:
    - **13:00 (Hapon)**: Warm bright daylight `Color(1.0, 0.96, 0.90)`
    - **16:30 (Dapit-hapon Eve)**: Amber golden hour `Color(1.0, 0.80, 0.58)`
    - **17:30 (Dapit-hapon Sunset)**: Fiery orange sunset `Color(0.98, 0.52, 0.25)`
    - **18:00 (Orasyon / Curfew)**: Deep magenta/purple twilight `Color(0.48, 0.28, 0.52)`
    - **20:30 (Gabi / Tanod Patrol)**: Deep nocturnal barrio blue `Color(0.08, 0.11, 0.23)`
- **Signals**:
  - `time_tick(day, hour, minute)`: Emitted on every in-game minute change.
  - `hour_tick(day, hour)`: Emitted on every full hour.
  - `day_tick(day)`: Emitted on midnight / day increment (fully backwards-compatible with reference code).
  - `period_changed(period, period_name)`: Emitted upon crossing period thresholds.
  - `curfew_started()` & `curfew_ended()`: Triggers Angelus church bells, HUD alerts, and Tanod AI state machine.
- **Configurable Time-Scale**:
  - `minutes_per_second`: Controls simulation speed (default: `1.0` -> 1 real second = 1 in-game minute, 5-minute daytime play window).
  - `is_paused`: Pauses clock during dialogue, minigames, or pause menus.

---

## 📟 Cozy Barrio Analog Clock HUD (`day_night_hud.gd` & `analog_clock.gd`)

A cozy, hand-drawn rustic analog clock and atmospheric HUD (`CanvasLayer`) positioned in the top-right corner of the screen:

- **24-Hour Sun & Moon Analog Dial (`clock_frame.png` & `clock_hand.png`)**:
  - **Thematic Dial**: Features a wooden circular frame with tied ropes. The left hemisphere depicts daytime (bright sun and fluffy clouds over blue sky), and the right hemisphere depicts nighttime (crescent moon and stars over midnight indigo).
  - **Concentric Rotating Hand**: The carved wooden pointer's hub is pixel-fitted to `(274.7, 272.9)` so it rotates with zero wobble.
  - **Time Progression Mapping**:
    - `06:00` (Dawn / *Bukang-liwayway*): Points South (90°, bottom rope tie) entering the daytime/sun hemisphere.
    - `12:00` (Noon / *Tanghali*): Points West (180°, left rope tie) directly at the bright Sun.
    - `18:00` (Curfew / *Orasyon*): Points North (270°, top rope tie) entering the nighttime/moon hemisphere.
    - `00:00` (Midnight / *Hatinggabi*): Points East (0°, right rope tie) directly at the Crescent Moon.
  - **Flexible Modes**: Inspector toggle `use_24_hour_dial` defaults to `true` (24h Day/Night dial), and can be toggled to `false` for standard 12-hour wall clock movement.
- **Parchment Time Box**:
  - Set inside the wooden-framed parchment box beside the dial, presenting time in warm, readable typography:
    - **Current Time**: 12-hour formatted time (e.g. `01:00 PM`) in deep espresso typography (`#29170a`).
    - **Day Counter**: Current in-game day and Tagalog day of week (e.g. `Araw 1 • Lunes`) in warm mahogany (`#5c3d1f`).
    - **Atmospheric Period Badge**: Dynamically tinted stage with matching icon (e.g. `🌤️ Hapon`, `🌇 Dapit-hapon`, `🔔 Orasyon`, `🌙 Gabi`).
- **Hanging Wooden Notification Popup (`notification.png` & `rope_connecting_notification_and_clockframe.png`)**:
  - Suspended directly beneath the clock frame with authentic hanging rope ties, perfectly matching the ideal layout reference (`ideal_notification_popup_look.png`).
  - **Slide-Down Transition**: Retracts smoothly behind the clock frame and slides down with tactile bounce (`TRANS_BACK`, `EASE_OUT`) when notifications trigger.
  - **Clean Layered Masking**: Positioned underneath the clock frame with `clip_contents = true`, ensuring the top of the ropes and board emerge seamlessly from under the clock frame and dial without exposing unwanted artwork edges.
  - **Concise Alerts**: Clean and concise notification text (e.g. `Curfew Alert` at 6:00 PM and `Curfew Lifted` at 5:00 AM) styled in retro pixel typography on the wooden plaque.
- **Interactive Tap-to-Transition Day/Night Atmosphere (`analog_clock.gd` & `day_night_cycle.gd`)**:
  - **Dual Tap Zones**: Tapping or clicking either the **analog clock dial** (left hemisphere) or the **digital time UI / parchment box** (right hemisphere) triggers a smooth day/night atmospheric transition.
  - **Tactile UI Touch Feedback**: Features instant tap response (`MOUSE_FILTER_IGNORE` on child labels, `MOUSE_FILTER_STOP` on clock widget), elastic bounce pop (`1.06x`, `TRANS_BACK`), and pointing hand cursor shape (`CURSOR_POINTING_HAND`) for immediate tactile responsiveness.
  - **Authentic Day $\leftrightarrow$ Night Target Hours (6:00 PM Night & 6:00 AM Day)**:
    - **Day to Night**: When tapped during daytime, smoothly transitions to **6:00 PM (18:00)** — the sacred Angelus / *Orasyon* curfew hour when bells toll and nightfall begins.
    - **Night to Day**: When tapped during nocturnal / curfew hours, smoothly transitions to **6:00 AM (06:00)** — lifting the curfew and returning bright morning daylight.
    - Seamlessly advances the day counter (`current_day += 1`) when crossing midnight.
  - **Cinematic Atmospheric Color Changing Animation**:
    - Rather than an instant time jump, the ambient `CanvasModulate` light smoothly interpolates across calibrated Philippine lighting keyframes over `transition_duration` (default: `1.8s`, `TRANS_SINE`, `EASE_IN_OUT`):
      - **Day to Night (to 6:00 PM)**: Daytime sunlight smoothly warms into golden hour, fiery orange sunset (*Dapit-hapon* at 17:30), and purple twilight (*Orasyon* curfew bells at 18:00).
      - **Night to Day (to 6:00 AM)**: Nocturnal darkness glides across midnight (gracefully advancing the day counter), soft violet dawn (*Bukang-liwayway* at 5:30 AM), golden morning sunrise, and into bright sunlight at 6:00 AM.
    - The carved analog clock hand glides continuously around the dial in sync with the sky color.
    - Digital time strings and atmospheric period badges rapidly sweep forward in real-time.
    - Player ground lighting and curfew alerts trigger seamlessly during the transition.
  - **Celestial Shimmer Glow**: Clock widget illuminates with a warm celestial amber modulate pulse (`Color(1.15, 1.12, 1.04)`) during active transitions and smoothly returns to restful tint upon completion.
  - **Duplicate Tap & Re-entrant Immunity**: Rapid or re-entrant taps during an active transition are safely debounced without aborting or resetting the in-flight animation.
  - **Configurable Inspector Exports**:
    - `transition_duration`: Animation duration in seconds (default `1.8s`).
    - `day_target_hour`: In-game target hour for daytime transition (default `6.0` = 6:00 AM).
    - `night_target_hour`: In-game target hour for nighttime transition (default `18.0` = 6:00 PM).
    - `transition_trans_type` & `transition_ease_type`: Customizable easing curves.
- **Developer Debug Shortcuts**:
  - <kbd>4</kbd>: Toggle 4x Fast-Forward time flow for testing.
  - <kbd>T</kbd>: Advance 1 hour.
  - <kbd>C</kbd>: Jump to 5:55 PM (Curfew eve) to test curfew bells and transition.
  - <kbd>N</kbd>: Smoothly toggle/transition between Day and Night.
  - <kbd>P</kbd>: Pause / Resume time flow.

---

## ⏩ Fast-Forward Testing Button (`scenes/ui/fast_forward_button/`)

A dedicated testing button positioned on the **left side** of the HUD (`offset_left = 24.0`, vertically centered between the clock and movement controller) to rapidly accelerate time:

- **4x Time Acceleration**: Toggles [`DayNightCycle`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/day_night_cycle/day_night_cycle.gd) progression from standard 1x (1 in-game minute per second) to 4x (4 in-game minutes per second -> 1 in-game hour in 15 seconds), enabling rapid validation of daytime lighting palettes, analog clock hand sweeping, and 6:00 PM curfew alerts.
- **Custom UI Button Asset**: Styled with [`fastforward_button.png`](file:///home/usoy/Documents/GameProjects/kaidto/assets/ui/fastforward_button.png) matching the cozy carved wooden aesthetic.
- **Tactile Visual Feedback**:
  - **Press Compression & Bounce**: Extends [`ActionButton`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/action_buttons/action_button.gd) with smooth `0.9x` press compression and `1.12x` elastic pop on release.
  - **Warm Active Amber Glow**: Modulates warmly (`Color(1.25, 1.18, 0.88)`) when fast-forward is active and dims to restful tint (`Color(0.85, 0.85, 0.85)`) when idle.
  - **Tactile Speed Badge**: Embedded "4x" status badge that illuminates in bright golden amber when active.
  - **Keyboard Shortcut Badge**: Optional pixel-art `[4]` key hint badge rendered with `pixelated.ttf`.
- **Bidirectional Hotkey Sync**: Bound to developer hotkey <kbd>4</kbd>; keyboard press triggers on-screen tactile bounce and synchronizes button state.
- **Modular Sub-Component Architecture**:
  - [`fast_forward_button.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/fast_forward_button/fast_forward_button.gd): Reusable standalone button component managing time multiplier toggle, hotkey, and DayNightCycle signals (< 150 lines).
  - [`fast_forward_button.tscn`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/fast_forward_button/fast_forward_button.tscn): Pre-configured UI scene with speed badge and keyboard hint.

---

## 🕹️ Tactile Action Buttons HUD Cluster (`scenes/ui/action_buttons/`)

An ergonomic, thumb-friendly cluster of rustic carved wooden action buttons positioned in the **bottom-right corner** of the screen:

- **Button Elements**:
  - **Interact (`interact_button.png`)**: Primary action button featuring the hand glyph. Anchored in the bottom-right focal point (`84x84 px`, pivot `(42, 42)`), bound to <kbd>E</kbd> / <kbd>Space</kbd> / Gamepad <kbd>A</kbd>.
  - **Run / Sprint (`run_button.png`)**: Mobility toggle button featuring the running figure glyph. Positioned horizontally adjacent to Interact (`76x76 px`, pivot `(38, 38)`), bound to <kbd>Shift</kbd> / Gamepad <kbd>B</kbd>. Toggles sprinting speed (`200 px/s`) and updates with an active energetic glow.
  - **Flashlight (`flashlight_button.png`)**: Utility toggle button featuring the torch light glyph. Positioned vertically above Interact (`76x76 px`, pivot `(38, 38)`), bound to <kbd>F</kbd> / Gamepad <kbd>Y</kbd>/<kbd>X</kbd>. Toggles the nocturnal beam with an active warm halogen glow.
- **Ergonomic Layout Geometry**:
  - Arranged in an intuitive triangular/arc cluster in the bottom-right quadrant (`anchor_right = 1.0`, `anchor_bottom = 1.0`).
  - Comfortably spaced with 30px touch margins to prevent accidental mis-taps on touch devices while preserving full screen visibility.
- **Bidirectional Player Synchronization**:
  - Clicking or tapping on-screen buttons instantly triggers corresponding actions on the `Player` controller.
  - Pressing keyboard hotkeys or gamepad buttons causes the corresponding on-screen buttons to animate their press and bounce effects in real time.
- **Tactile Visual Feedback**:
  - **Press Compression**: Buttons smoothly scale down to `0.9x` on `button_down` and spring back to `1.0x` on release via `Tween`.
  - **State Modulate**: Active toggles illuminate warmly (`Color(1.15, 1.15, 1.0, 1.0)`), while inactive states remain restful (`Color(0.85, 0.85, 0.85, 0.92)`).
  - **Action Bounce**: Emitting actions triggers an elastic pop animation (`Vector2(1.12, 1.12)`).
- **Keyboard Shortcut Badges**:
  - Pixel-art hotkey badges (`[F]`, `[SHIFT]`, `[E]`) rendered with `pixelated.ttf` on cozy rustic stylebox pills.
  - Can be toggled on/off via inspector property `show_keyboard_hints`.
- **Modular Component Architecture**:
  - [`action_button.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/action_buttons/action_button.gd): Reusable single button component managing press tweens and state modulation (~50 lines).
  - [`action_buttons.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/action_buttons/action_buttons.gd): Cluster manager coordinating Player signals, action dispatch, and hint visibility (~148 lines).

---

## 🎯 Hybrid Mobile Movement Controller (`scenes/ui/movement_controller/`)

An authentic, thumb-friendly hybrid controller combining a **360-degree analog virtual joystick** with a **4-way directional arrow D-pad**, positioned in the **bottom-left corner** of the screen (`ideal_control.png` design):

- **Unique Dual Control Mechanics**:
  - **360° Analog Dragging**: Touching anywhere within the base ring allows smooth analog steering of the center wooden puck (`joystick_knob.png`). The vector is normalized with deadzone filtering and clamped strictly to `max_radius` (46 px).
  - **Direct Arrow Tap (D-Pad)**: Tapping directly on any of the 4 cardinal arrows (Up, Right, Down, Left) activates an immediate cardinal movement vector with tactile press compression (`scale(0.95)`) and bounce feedback.
  - **Dynamic Directional Highlighting**: As the player drags the analog stick in any direction, the corresponding arrow(s) illuminate warmly (`Color(1.35, 1.25, 0.95)`) to communicate facing direction.
  - **Snappy Spring-Back Return**: Releasing the thumb triggers a smooth elastic quadratic tween (`< 150ms`) snapping the puck back to center and clearing all active movement vectors and simulated actions.
- **Symmetric Arrow Asset Optimization**:
  - Eliminates redundant image assets by reusing a single master arrow texture (`joystick_arrow.png`) duplicated 4 times and rotated symmetrically around the central pivot:
    - **Up Arrow**: `0°` rotation (`Vector2(0, -1)`).
    - **Right Arrow**: `90°` rotation (`Vector2(1, 0)`).
    - **Down Arrow**: `180°` rotation (`Vector2(0, 1)`).
    - **Left Arrow**: `270°` rotation (`Vector2(-1, 0)`).
- **Player & InputMap Integration**:
  - Directly feeds high-precision analog vector to `Player.touch_movement_vector` for 8-way and isometric navigation.
  - Dispatches standard synthetic Godot InputMap actions (`move_up`, `move_down`, `move_left`, `move_right`) to support legacy scripts and seamless multi-input play.
- **Touch & Mouse Emulation**:
  - Configured with `pointing/emulate_touch_from_mouse=true` in `project.godot` for seamless testing on desktop and mobile devices.
- **Modular Component Architecture**:
  - [`movement_arrow.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/movement_controller/movement_arrow.gd): Reusable arrow component managing highlight modulate, press compression, and bounce animation (65 lines).
  - [`movement_controller.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/movement_controller/movement_controller.gd): Main controller coordinating touch events, knob dragging, clamping, and arrow states (141 lines).
  - [`joystick_input_bridge.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/movement_controller/joystick_input_bridge.gd): Decoupled helper bridging vector outputs to Player and Godot InputMap actions (51 lines).
  - [`movement_controller.tscn`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/ui/movement_controller/movement_controller.tscn): Pre-configured bottom-left UI layout.

---

## 🏃 Taguan (Hide & Seek) Minigame System

An authentic cultural recreation of the traditional barrio game *Taguan*:

- **Modulated Playmate NPCs (`scenes/characters/npc/playmate.tscn`)**:
  - Reuses the player's 8-directional sprite sheets via `CanvasItem.modulate` to generate unique barrio playmates without asset bloat:
    - **Jun-jun**: Terracotta Orange tint (`Color(1.2, 0.65, 0.45)`), 210 px/s sprint speed.
    - **Carlo**: Sky Blue tint (`Color(0.55, 0.85, 1.15)`), 195 px/s sprint speed.
    - **Maya**: Mint Lime tint (`Color(0.75, 1.1, 0.75)`), 175 px/s sprint speed.
  - Autonomous steering towards targets (`move_to`), synchronized 8-directional walk/idle animations, retro floating nametags, and bush concealment alpha fading.
- **Proximity Invitations & Speech Bubbles (`scenes/characters/npc/components/playmate_interactor.gd`)**:
  - Proximity detection prompts: Approaching a friend displays tactile prompt `[E] Yayain si Jun-jun`.
  - Authentic spoken dialogue bubbles: Friends respond with animated speech bubbles (*"Tara, Taguan tayo! Maghanap ka ng Base Tree!"*).
- **Autonomous Wander, Anti-Clustering & Authentic Kid AI (`playmate_wander_controller.gd` & `playmate_kid_behavior.gd`)**:
  - **Anti-Clustering & Dynamic Flocking**: Playmates maintain personal space using real-time peer separation forces and archetype formation offsets. Rather than clustering into a tight conga-line or overlapping onto the player's coordinates, each friend holds their own natural slot:
    - **Jun-jun**: Eager scout flanking forward-right (+37° offset, 55px distance).
    - **Carlo**: Relaxed trailer lagging behind-left (+137° offset, 75px distance).
    - **Maya**: Cautious nature-observer flanking left (-43° offset, 62px distance).
  - **Curiosity Wandering & Prop Exploration**: When near the player or idling, kids have their own minds and wander autonomously. They detect nearby barrio props (bushes, rocks, trees) within 120px and stroll over to inspect them (*"Uy, silipin ko 'to!"*, *"May butiki yata rito"*, *"Pwedeng taguan 'to!"*).
  - **Idle Look-Around Fidgets**: When pausing, playmates periodically glance around in random 8-way directions instead of unnaturally staring fixedly at the player.
  - **Authentic 90s Filipino Childhood Banter**: Invited friends spontaneously share charming barrio dialogue (*"Bilisan mo naman!"*, *"May nahuli akong tutubi kanina!"*, *"Ang init naman..."*, *"Ang ganda ng mga halaman!"*), plus catch-up shouts (*"Hoy hintayin mo 'ko!"*) when sprinting after a moving player.
  - **Straight & Purposive Barrio Walking (`playmate_itinerary_planner.gd`)**: Replaces erratic, small-circle random wandering with straight, purposive travel along an ordered itinerary of distinct village landmarks (houses, landmark trees, base spots). Playmates traverse hundreds of pixels across the village rather than getting trapped in a tiny 140px circle near their front door.
  - **Non-Reversal & No Sudden Turn-Around**: Ensures NPCs advance monotonically forward along the itinerary loop without doubling back or snapping 180° turns mid-walk. Recent destination history (`record_visit`) prevents immediate return to previous spots.
  - **Arrival Dwell & Natural Destination Lingering**: When arriving at a destination (e.g., friend's house, plaza tree, scenic rock), the playmate cleanly halts and enters a natural dwell pause (3.0-5.5s), glancing around and fidgeting authentically like a child before departing for the next location in the itinerary.
  - **Inspector-Configurable Patrol Locations**: Developers can assign custom `@export var patrol_locations: Array[Vector2]` on `Playmate` or `PlaymateWanderController` directly in the Godot inspector. If empty, the NPC automatically generates a non-self-intersecting perimeter circuit across barrio landmarks.
  - **Barrio Village & Settlement Architecture (`barrio_map.tscn`)**: Reuses modular Bahay Kubo houses (`house.tscn` and `house_nipa.tscn`) placed across the map to establish an authentic Filipino settlement layout complete with homes, acacia trees, mango trees, and hiding bushes, all registered under `"houses"` and `"props"` groups for NPC curiosity and gameplay interactions.
  - **Reliable Home Assignment**: Playmates resolve their named home houses through scene groups or a resilient scene-tree fallback, including deferred initialization when the barrio is assembled at runtime.
  - **Natural NPC Pause on Approach / Bump**: When uninvited, playmates never run away or avoid the player; if the player approaches within 45px or bumps into them, the playmate naturally pauses walking, halts movement, and faces the player.
  - **Companion Travel When Invited**: Once invited, playmates travel with the player in search of more kids, following comfortably while pausing if close (<50px) so as not to hinder the player's walking path.
  - **Autonomous Peer-to-Peer Invitation Chain**: While traveling with the player, invited playmates retain their own autonomous behavior and can spot uninvited friends, excitedly shout (*"Yayain ko si Carlo!"*), and sprint over to recruit them.
  - **Base Tree Gathering**: Once friends are recruited and a Base Tree is selected, playmates loiter comfortably around the active Base Tree awaiting the start of the match.
- **Dynamic Base Tree Selection & Nocturnal Restriction (`scenes/objects/taguan/taguan_base_spot.tscn`)**:
  - **Nocturnal Schedule (18:00 - 06:00)**: Tagu-taguan is traditionally played under the bright moonlight. Base spots and playmate invitations are strictly nocturnal:
    - **Daytime (06:00 - 18:00)**: Tree prompts indicate `(Sa gabi pa ang Taguan)` and reject interaction; playmates respond with daytime banter reminding the player (*"Sa gabi tayo mag-Taguan, 'pag maliwanag ang buwan!"*).
    - **Nighttime (18:00 - 06:00)**: Prompts update to `[E] Gawing Base` and `[E] Yayain si <Name>`. When night falls, the coordinator broadcasts a HUD notification: *"Maliwanag ang Buwan!"*.
  - **Full Barrio Tree Coverage & Calibrated Radius**: Walk up to any large tree in the barrio (Mango, East Acacia, West Acacia, Plaza trees) from any approach (calibrated 56px radius matching the chalk ring) and press <kbd>E</kbd> or the HUD Interact button to designate it as the match's Mother Tree (*Puno / Base*).
  - Procedural ground chalk ring (`_draw()`) indicates the active base with mutual exclusion across all trees in the barrio.
  - **Base Selection vs Match Start Separation**: Designating a tree as the base tree solely marks `active_base` and summons invited companions to assemble; it never automatically starts the match.
  - **Group Recruitment Requirement (Min 3 Participants)**: Traditional barrio Taguan with Maiba Taya requires at least 3 participants (Player + at least 2 invited playmates) to resolve palm-flip minority outcomes. Interacting with the base before recruiting enough friends alerts the player (*"Kulang pa sa kalaro! Kailangan ng kahit 2 kalaro para makapag-Taguan!"*) and preserves match setup until the group is assembled.
  - Contextual prompt switching: `(Sa gabi pa ang Taguan)` -> `[E] Gawing Base` -> `★ Base ng Taguan` -> `[E] Save!`.
- **Seeker AI Line-of-Sight Vision Cone (`scenes/characters/npc/components/seeker_vision_cone.tscn`)**:
  - 85-degree field-of-view, 220px view distance with 2D physics raycasts respecting terrain and buildings.
  - Full concealment bypass: hiders inside `HidingBush` entities are 100% invisible to the Seeker.
  - **Real-Time Line-of-Sight & Stealth Diagnostics (`show_debug_los`)**: Visualizes live ray indicators matching the *NPC Sensing & Steering Guide*: green solid lines for unoccluded visible targets, red contact lines with 'X' markers for obstacles/walls blocking line of sight, and red perimeter rings for concealed hiding spots (`HidingBush`).
  - Synchronized with `Playmate.taguan_state == TAYA` and directional facing.
- **Top-Down Character Pass-Through Physics (Layer 2 vs Layer 1)**:
  - Standard top-down character collision model: Player and Playmates reside on Physics Layer 2 (`collision_layer = 2`) and mask only Layer 1 (`collision_mask = 1`, StaticBody2D terrain, walls, trees, rocks).
  - Characters pass smoothly through each other, preventing player trapping, doorway wedging, or getting stuck after bumping into each other.
- **Multi-Whisker Radar Array & Context Steering Engine (`whisker_radar.gd`, `context_steerer.gd`, `playmate_obstacle_avoider.gd`)**:
  - **Multi-Whisker Radar Array (`whisker_radar.gd`)**: Directly implementing the *NPC Sensing & Steering Prototype* radar array, projecting 11 forward-facing whiskers evenly distributed across a 110-degree forward arc (-55° to +55°), plus two wide lateral awareness whiskers (±80°) for corner clearance (13 total rays). Forward whiskers are elongated (36px) for base lookahead, tapering to 26px flank whiskers and 20px lateral whiskers.
  - **Speed-Adaptive Lookahead Scaling (`whisker_radar.gd`)**: Whisker lengths scale dynamically proportional to current character velocity (0.8x at crawl up to 1.6x at full sprint), providing ample reaction distance for high-speed evasion while retracting in tight indoor spaces to prevent false obstacle flags.
  - **Context Steering Engine (`context_steerer.gd`)**: Computes **Interest Maps** aligned with the current navigation goal and **Danger Maps** penalized by obstacle proximity. Features neighbor danger bleeding (0.35) to prevent corner clipping and single-side clustering to prevent deadlock when facing obstacles head-on.
  - **Corridor Squeeze Mode (`context_steerer.gd`)**: When traversing narrow alleys, doorways, or garden fences with parallel side obstacles, danger bleeding is dampened on the open center corridor, empowering NPCs to stride confidently through tight gaps without flank oscillation.
  - **Corner-Rounding & Apex Cutting (`context_steerer.gd`)**: Projects movement along obstacle surface tangents at corner boundaries, pulling NPCs smoothly through curved Bezier-like trajectories around buildings and rocks without bumping or hugging walls too tightly.
  - **Dynamic State Steering (`playmate_steering_navigator.gd`)**:
    - **Curiosity Wander (`WANDER`)**: Roams and explores the barrio, smoothly contouring around props and trees. Autonomous exploration checks for environmental props and prioritized audio cues (`FootstepCue` rustles, twig cracks), heading over to investigate nearby disturbances before exploring static props.
    - **Follow Target (`FOLLOW`)**: Tracks leader or companion with an arrival standoff buffer distance (`55.0px`). Features an **exponential easing deceleration curve** within the slow radius (buffer + 35px) for natural, fluid stops rather than abrupt linear snaps, with anticipatory 8-way turn facing into the steering direction.
    - **Threat Evasion (`FLEE`)**: Generates repulsive vectors directly away from threats (e.g., Seeker or danger). Used during Taguan sprints if the Seeker attempts to cut off the hider's path to the base, evading the threat before circling back to base.
  - **Footstep Sound-Cue Priority Scheduling (`playmate_kid_behavior.gd`)**: Companion and curiosity exploration automatically sorts environmental targets by type and distance, immediately prioritizing transient footstep sound cues within earshot before defaulting to static bushes or trees.
  - **Barkada Multi-Agent Flocking (`playmate_kid_behavior.gd`)**: Enhances companion group travel with Boids-style heading alignment and cohesion force, gently matching leader travel vectors so the group walks and runs naturally as an authentic childhood *barkada*.
  - **Predictive Lead Pursuit & Interception (`taguan_seeker_ai.gd`, `taguan_match_coordinator.gd`)**: Seeker calculates lead interception trajectories toward base when pursuing spotted runners, cutting across their angle of approach rather than trailing behind in a linear tail-chase.
  - **In-Engine Whisker & LOS Debug Visualizer & Runtime `F3` Toggle (`playmate.gd`)**: Pressing `F3` or toggling `@export var debug_draw_whiskers: bool` renders the radar beams in real time directly on the NPC canvas: blue lines (`#40a6ff`) with endpoint dots for clear open rays, and red/orange lines (`#ff594d`) with contact point dots when intersecting world geometry, matching the prototype design guide 1:1. Also toggles `show_debug_los` on active vision cones.
  - **Contact Slide Normal Redirection**: When physical contact occurs with world obstacles, `Playmate` captures the collision normal from `get_slide_collision()` and projects the movement vector along the surface tangent (`desired_dir.slide(normal)`), allowing characters to glide naturally around corners and along fences.
  - **Anti-Stuck Watchdog**: Monitors displacement over a continuous sample interval. If an NPC attempts to move toward a target but progresses less than 3.5px over `0.65s`, it triggers an anti-stuck sidestep nudge. If trapped past `1.3s`, it emits `stuck_abandoned` to cancel the unreachable destination and trigger an idle recovery pause instead of running indefinitely into walls.
  - **Clear Wander Target Validation**: Before setting an autonomous wander destination, `PlaymateObstacleAvoider.find_clear_wander_target()` samples prospective points against world colliders using `PhysicsPointQueryParameters2D`, ensuring kids never pick destinations inside trees, rocks, or buildings.
- **Reliable Proximity Interaction & Multi-Layer Area2D Detection (`playmate_interactor.gd`)**:
  - `PlaymateInteractor` Area2D is configured with `collision_mask = 3` (Layer 1 + Layer 2) and an expanded `56px` interaction radius with fallback physical distance polling in `_physics_process(delta)`.
  - Guarantees `[E] Yayain/Kausapin` interaction prompts reliably appear and function when approaching or passing through NPCs, avoiding missed collision events or stopping-distance deadzones.
- **Base Sideline Waiting Positions & Crowd Separation (`taguan_match_coordinator.gd`)**:
  - Eliminated base crowding and stacking: caught and saved characters automatically navigate to dedicated sideline waiting rows outside the 80px base tag zone.
  - Caught hiders stand on the East sideline (+95px from base), and Saved hiders stand on the West sideline (-95px from base), spaced 32px apart vertically so they never collide or hinder active runners.
  - Facing synchronization: spectator characters face inward toward the base tree to watch the round unfold.
- **Enhanced NPC Night Lighting & Vision Cone Flashlight**:
  - **Player-Exclusive Feet Ground Light**: Ground circle lighting (`$PointLight2D` at the feet) is reserved exclusively for the player character and removed from NPCs to prevent visual clutter and keep player grounding distinct.
  - **Directional Flashlight PointLight2D on Seeker**: `SeekerVisionCone` contains a dynamic nocturnal flashlight beam (`$Flashlight`, PCF5 soft dynamic shadows, `energy = 1.0`, 220px reach) that smoothly rotates with the seeker's gaze and illuminates barrio paths and obstacles in real time.
- **Intelligent Seeker AI & Stealth Mechanics**:
  - **Normal Walking Speed & Natural Observation**: The Seeker patrols at a calm, natural walking speed without rapid or unnatural 360-degree spinning. Look-around pauses (2.0s - 3.2s) feature gentle, subtle head glances rather than jarring frame-by-frame rotations.
  - **Footstep Sound Hearing & Investigation**: If a hider moves quickly within hearing distance (rustling nearby footsteps or `FootstepCue` markers), the Seeker turns in the direction of the sound and actively walks over to investigate the location.
  - **Simultaneous Multi-Hider Spotting & "Bong!" Catch**: The Seeker remembers the names of all spotted hiders. If multiple hiders are visible within the vision cone at once, both are spotted simultaneously (*"BONG LAHAT! Takbuhan sa Base!"*).
  - **Base Tagging & Independent Survival**: When the Seeker wins the footrace back to the base, all currently spotted hiders are tagged out (*taya*). Conversely, if a hider is unseen, they remain safe and can stealthily sneak to the base to save themselves or achieve a *"Save All!"*.
  - **Hiding Spot Investigation & Base Guarding**: Seeker patrols toward barrio bushes, trees, and obstacles, periodically looping back to monitor the base.
- **"Maiba, Taya!" Dedicated Circular Hand Selection Scene (`scenes/minigames/taguan/maiba_taya_circle_scene.tscn` & `maiba_taya_logic.gd`)**:
  - Culturally authentic Filipino hand-reveal ritual to decide who becomes the Seeker (Taya) once a base tree is chosen.
  - **Radial Circular Hands Layout**: Exactly matching traditional circle play, participating player and NPC hands are multiplied and arranged in a circle facing inward toward the central chant logo (*"MAIBA, TAYA!"*).
  - **Initial Face-Down State (`hand_back.png`)**: Every participant's hand starts face-down showing the back of the hand.
  - **Player Throw & NPC Autonomous Selection**: When the player selects **Taob (Palm Down)** or **Tihaya (Palm Up)** using the bottom action buttons, the NPCs autonomously randomize their choices.
  - **Flip Reveal Animation**: Hands play a 3D-style horizontal flip animation (`scale:x` tween) simultaneously revealing their thrown hand ([`hand_back.png`](file:///home/usoy/Documents/GameProjects/kaidto/assets/ui/maiba_taya/hand_back.png) or [`palm.png`](file:///home/usoy/Documents/GameProjects/kaidto/assets/ui/maiba_taya/palm.png)).
  - **Unique Minority Reduction & Equal Number Retry**:
    - The minority / least choice remains in contention (*"Laban!"*), while the majority are declared safe (*"Ligtas!"*) and softly dim out.
    - If there is an equal count between up and down (e.g., 2 up vs 2 down, or unanimous), everyone retries (*"Pantay ang bilang! Ulitin natin!"*).
    - Rounds continue until exactly **1 unique candidate** remains, crowning them as the **Seeker (`Taya`)**!
  - **Inward Hand Orientation & Focus Isolation**: Hands point inward towards each other in the circle (`rotation = angle - PI/2`). To maximize focus during the ritual, the `CanvasLayer` is elevated to `layer = 15` (above `DayNightHUD` layer 10) and gameplay UI controls (analog clock, fast forward, virtual joystick, action buttons) are temporarily occluded and hidden beneath the backdrop until the match starts.
- **Match Coordinator & Authentic Chant HUD (`scenes/minigames/taguan/`)**:
  - Full match lifecycle: Base Tree designation -> "Maiba Taya!" Seeker selection -> 15-second rhythmic chant countdown (*"Tagu-taguan, maliwanag ang buwan!"*) -> autonomous hider scatter -> Seeker patrol & base sprint -> *"Bong!"* vs *"Save!"* / *"Save All!"* resolution.
  - Tactile wooden banner HUD widget (`taguan_hud.gd`, 83 lines, `<150` lines rule compliant) featuring live chant subtitle sync, countdown display, and live player status (*"Nakatago: 3 | Ligtas: 0 | Huli: 0"*).
- **Seeker Base Circle Restriction & Anti-Cheating Warning (`taguan_match_coordinator.gd`)**:
  - **Base Circle Containment**: During the 15-second counting chant phase (`MatchPhase.COUNTING`), the Seeker (*Taya*) is strictly confined to the mother tree's sacred chalk circle (`chalk_radius = 56.0px`).
  - **Physical Edge Clamping**: If the Seeker attempts to wander out of the circle, follow scattering hiders, or peek ahead of time, their position is smoothly clamped back within the perimeter and their outward velocity is zeroed.
  - **Hanging Signboard Warning Notification**: Stepping against or outside the boundary triggers an authentic Filipino barrio alert banner using the HUD notification system:
    - Title: *"Bawal Dumaya!"*
    - Subtitle: *"Bumalik sa bilog ng Base habang nagbibilang!"*
  - **Anti-Spam Debounce**: Enforces a 2.5-second cooldown timer between repeated notification signboards while continuously tracking `cheat_warning_count` for moral behavior evaluation.
- **Closed Eyes Counting Simulation (Pitch Black Counting Screen)**:
  - When the player is the Seeker (*Taya*), the screen simulates closing one's eyes (*nakapikit*) during the 15-second chant countdown.
  - The `DayNightCycle`'s CanvasModulate ambient color is temporarily overridden to pure black (`Color(0, 0, 0, 1.0)`).
  - Only the player character and their immediate circular foot lighting (`PointLight2D`) remain faintly visible, preventing the player from peeking at where playmates run to hide.
  - Playmates automatically extinguish their flashlights during hiding states to maintain genuine stealth.
  - The HUD displays an authentic subtitle reminder: `🙈 NAKAPIKIT ANG MATA (Bawal sumilip!)`.
  - When countdown finishes and `SEEKING` begins, ambient lighting is smoothly restored.
- **Dynamic Hiding Planner & Tactical Cover AI (`taguan_hiding_planner.gd`)**:
  - Replaces predictable sequential bush hiding with barrio-wide tactical spot evaluation.
  - Gathers all nearby cover elements within 420px (bushes, large trees, bahay kubo houses, rocks).
  - **Rear-Cover Geometry**: For solid props (trees, houses, rocks), calculates reverse vantage positions relative to the base tree (`prop_pos + (prop_pos - base_pos).normalized() * offset`) so hiders hide behind the prop relative to the base tree.
  - Shuffles candidate locations and assigns unique, non-overlapping spots to each hider.
  - **Panic Dash**: If the seeker gets too close (within 52px) of a concealed hider, the hider panics and initiates a high-speed dash race towards the base tree!
- **Perimeter Darkness Vignette Overlay (`vignette.gdshader` & `vignette_overlay.gd`)**:
  - Fullscreen screen-space shader attached to the barrio HUD (`DayNightHUD`) that darkens and completely blackens peripheral world views outside a defined radius centered on the player.
  - Dynamically calculates viewport aspect ratio and projects the player's world coordinates into normalized screen UV coordinates (`player_screen_pos`).
  - Implements a smoothstep gradient (`inner_radius = 0.28`, `outer_radius = 0.48`) that transitions into pure pitch black (`vec4(0.0, 0.0, 0.0, 1.0)`).
  - **Conditional Taguan Seeker Trigger**: The vignette remains completely disabled (`vignette_opacity = 0.0`) during normal daytime/nighttime barrio exploration and when the player is playing as a hider. During Tagu-taguan, the countdown phase starts in pitch black (`ambient_color_override` for closed eyes), and the vignette smoothly transitions open (`set_active(true, 1.0)`) **only upon entering the seeking phase when the player is the Seeker (`Taya`)**, confining the player's search vision to their immediate perimeter. It deactivates immediately when the round concludes.
- **Call of Duty Style Directional Screen Sound Cues (`footstep_indicator_overlay.gd`, `footstep_cue.gd`, & `footstep_spawner.gd`)**:
  - **Screen-Space Directional Audio Cues**: Inspired by Call of Duty / tactical audio compass indicators, movements made by out-of-sight characters generate visual acoustic cues around the screen perimeter pointing towards the direction where the footstep noise occurred.
  - **Static Sound Origin (Not Following Character)**: Each footstep cue records the exact spatial coordinates where the footstep sound occurred. Cues do NOT dynamically track or follow moving characters across the screen; each step creates a discrete, fading sound ping with dual acoustic ripple arcs and a footstep icon.
  - **Tagu-taguan Conditional Gating**: Sound cues are strictly active **only when a Tagu-taguan match is in progress (COUNTING or SEEKING phases)**. Outside of Taguan matches (daytime, exploration, or round conclusion), footstep indicators remain completely silent and hidden.
  - **No Ground Footprint Decals**: No visual footprint decals are painted on the ground following characters, keeping the world environment clean and grounded.
  - **Fair NPC Seeker AI Integration**: Playmates acting as Seeker (*Taya*) detect footstep audio markers left by moving hiders within 110px. When heard, the seeker turns their gaze, aligns their vision cone and flashlight toward the noise origin, and spots running hiders fairly.

---

## 📜 Concept Note: Taguan GMRC & Cheating Confrontation System *(Planned Feature)*

In authentic Philippine childhood culture, fair play (*larong marangal*) is deeply valued, and cheating (*mandaraya / naninilip*) carries social consequences among barrio friends. This planned gameplay system introduces a **Good Moral and Right Conduct (GMRC)** moral dilemma mechanic tied to Taguan:

### 1. Trigger Condition & Escalation
- If the player is the Seeker and repeatedly breaches the base circle during counting (exceeding a threshold of warnings), or blatantly pursues a hider before finishing the chant:
  - The countdown immediately freezes.
  - An alert sound plays, and the playmates call out: *"Huy! Naninilip ka! Mandaraya!"*

### 2. The Interrogation Circle
- **Movement Freeze**: Player controls are locked as the match pauses.
- **Gathering Formation**: All participating playmates (Jun-jun, Carlo, Maya) emerge from their hiding spots and arrange themselves in an accusatory circle around the player.
- **Cinematic Camera Focus**: The camera centers on the circle with dramatic framing.

### 3. Interactive Dialogue & Moral Dilemma (GMRC Choices)
A branching dialogue prompt appears presenting the player with critical ethical choices:
1. **Tell the Truth (Aminin ang Kasalanan)**:
   - *"Pasensya na, sinilip ko nga... gusto ko lang kasing manalo."*
   - **Outcome**: The playmates are disappointed but appreciate the honesty. Friendship trust experiences only a minor ding, followed by a warm barrio redemption line (*"Sa susunod 'wag mo na uulitin ha? Ulitin natin ang bilangan!"*). The match restarts fairly from 15 seconds.
2. **Lie / Deny (Magdahilan o Magsinungaling)**:
   - *"Hindi ah! May tinatapakan lang akong bato / inilagan kong langgam!"*
   - **Skill / Risk Check**: A probability check based on prior friendship trust and current day relationship levels:
     - **Success (Nakapuslit)**: Friends grumble skeptically (*"Sige na nga, pero 'wag kang aalis sa bilog!"*), but trust slightly erodes and suspicion lingers.
     - **Failure (Nahuli sa Pagsisinungaling)**: An observant playmate (e.g. Maya or Carlo) points out the evidence (*"Kitang-kita kita, tumakbo ka kaya papunta sa damuhan!"*).
     - **Catastrophic Penalty**: The playmates refuse to continue (*"Ayoko na kalaro 'yan, mandaraya!"*). The Taguan match is aborted, the kids walk away, and NPC trust drops sharply, requiring restorative gestures or apologies in the following days to rebuild friendship.

---

## 🚀 Running the Project

Open the project in **Godot 4.7+** or execute via CLI:

```bash
# Run main scene
godot --scene res://scenes/world/barrio_map/barrio_map.tscn

# Run test suites
godot --headless -s test/test_fast_forward_button.gd
godot --headless -s test/test_movement_controller.gd
godot --headless -s test/test_action_buttons.gd
godot --headless -s test/test_day_night_cycle.gd
godot --headless -s test/test_flashlight_running_circle.gd
godot --headless -s test/test_flashlight_shadows.gd
godot --headless -s test/test_playmate.gd
godot --headless -s test/test_playmate_invitation.gd
godot --headless -s test/test_playmate_kid_behavior.gd
godot --headless -s test/test_seeker_vision_cone.gd
godot --headless -s test/test_taguan_base_spot.gd
godot --headless -s test/test_taguan_match.gd
godot --headless -s test/test_taguan_nocturnal_base.gd
godot --headless -s test/test_base_sidelines_and_seeker_ai.gd
godot --headless -s test/test_maiba_taya.gd

# Or launch Godot editor
godot --editor
```

## Agawan Base

Approach a playmate or Lino and press **E** or click **Interact**, then choose
**Invite to Play**. The Play menu opens with the party count and available
games. Choose **Keep inviting** to grow the same party, then reopen Play with
the **Play** button or **G**. Friends follow you between games.

Agawan Base opens when all six players are ready, including Kaidto. You can
also start it by pressing **E** on the north court. Regular playmates can play
Taguan at night with at least three players. The Play menu uses the selected
base or picks the nearest eligible tree.

- Move with **WASD** or the arrow keys.
- Press **Shift** for Sprint Burst and **Space** to Dodge Roll, or use the
  matching buttons. Both skills have cooldowns.
- Open team orders with **Q** or the orders button. Choose **1** to Attack,
  **2** to Defend, or **3** to Rescue. Team Rally briefly boosts your team’s speed
  when it is ready. Rescue sends the nearest free teammate to a caught player and
  keeps the other on defense. Once everyone is freed, the squad resumes its
  previous order.
- Returning to your own base gives you a fresh tag when you leave. On contact,
  the player who left their base more recently can tag. Home bases are safe.
  Take a route around the rocks, which block movement and tags. A green circle marks a runner you can tag. A red exclamation mark warns you when they can tag you. A tag briefly pauses play and shows
  who was tagged, then the camera follows them to a waiting line beside the
  enemy tree. Touch a teammate marked with an X to free them.
- Capture the enemy base or capture the entire opposing team to win.
  The match draws if time expires. Results award GMRC points to the barrio save.

Run `godot --headless --fixed-fps 60 --script test/test_agawan_base.gd` to check
the court rules, barrio invitations, and reward persistence.

## Tumbang Preso

Choose **Tumbang Preso** from the Play menu with three to six players, including
Kaidto. Everyone tosses a slipper toward the toe line to begin. The farthest
slipper from the line picks the first *tayá*.

- Move with **WASD** or the arrow keys.
- On your turn, drag opposite the target and release to throw. The dotted arc
  shows where your *pamato* will land. Return the drag to its starting point to
  cancel, or press **F** for a quick throw toward the current target.
- Hitters throw from behind the toe line. Once you throw, you can cross to pick
  up your highlighted slipper while others take their turns. If you miss, you
  can stay behind the line and use a spare on your next turn. Use **Shift** to
  dash or **Space** to roll while retrieving, or tap the matching buttons.
- As *tayá*, let throws reach the can. Set a fallen can upright and carry it
  back to the circle if it was knocked out. With the can upright, you can tag a
  hitter who has touched their slipper and is still on the can side of the toe
  line. The tagged hitter becomes *tayá*.
- A close tag asks whether you felt the contact. Admitting it earns Honesty.
  After three minutes, see your stats and GMRC rewards, then play again with
  the same party or return to the barangay.

The minigame follows the main [wikiHow Tumbang Preso rules](https://www.wikihow.com/Tumbang-Preso).

Run `godot --headless --fixed-fps 60 --script test/test_tumbang_preso.gd`
to check throwing, retrieval, role changes, and reward persistence.

## UI typography

The UI uses **Patrick Hand**, an OFL-licensed handwritten font, as its project
font. HUD text, keyboard hints, dialogue, and minigame labels share it; scaled
clock/signboard text uses MSDF rendering for smooth edges. Notifications wrap
inside the wooden signboard, and NPC speech leaves room for prompts and names.
See [asset credits](assets/CREDITS.md) for attribution and the included license.

Run `godot --headless -s test/test_readable_ui_font.gd` to check font inheritance,
notification wrapping, and representative text fitting at 1080x720.

## NPC navigation

Playmates use body-clearance paths around solid world props. Direct routes are
preferred; blocked routes use a local 24-pixel A* grid and collision-checked
waypoints. Search is bounded to 12,000 cells with a 192-pixel detour margin;
very large or enclosed routes can fail safely instead of running in place.
Moving destinations refresh at most four times a second.

Hiding assignments reject solid, unreachable, and crowded spots. Saved/caught
sideline positions shift around nearby obstacles, while ambient wandering cannot
replace an active Taguan recovery goal. Hiders become hidden only after actually
reaching their assigned cover.

Run these physics regressions from the project root:

```bash
godot --headless --fixed-fps 60 -s test/test_playmate_navigation.gd
godot --headless --fixed-fps 60 -s test/test_taguan_navigation_rounds.gd
```

## Sprint stamina

Players and playmates have 100 stamina. Moving while sprinting drains 25 per
real second; walking or standing restores 15 per second. An empty budget forces
a 70px/s slow walk until at least 25 stamina returns. Normal walking speed stays
unchanged. Run can remain requested during recovery and resumes when available;
toggle it off to cancel. Toggling run while standing does not consume stamina.

The **Lakas** meter appears above the touch joystick when energy is below full,
changes to **Pagod** during exhaustion, and fades away when recovered. It does
not intercept touch input. Returning home restores player and playmate stamina.
NPCs choose hiding routes that fit their current stamina and countdown budget.

Run `godot --headless --fixed-fps 60 -s test/test_stamina_controller.gd` for the
shared rules, speed limits, run-button synchronization, meter, and rest checks.

## Crouch and sound clues

Press **Ctrl** or tap **Yuko** to crouch. Crouching halves walking speed, overrides
sprint, and emits no new footsteps. NPC sight distance against crouching players
is 40% shorter, but close-range sight and physical tagging still apply. Standing
again resumes any run request that remains enabled. Resting at home clears crouch.

During Taguan, sprint steps create expanding noise rings with a 120-pixel hearing
radius. A nearby NPC Taya turns toward the recorded sound position and says
**May narinig ako!** Sight and cover still decide whether the runner is spotted;
noise does not track a runner after the sound was made. Existing sounds can
linger briefly after crouching. These are visual cues and AI hearing markers;
recorded footstep audio is separate work.

Active hiders cannot conceal inside bushes within 150 pixels of the base, and
NPCs cannot select hiding destinations in that area. Bush eligibility updates
when the base or the occupant moves. Ordinary exploration keeps its bush behavior.

Run `godot --headless --fixed-fps 60 -s test/test_crouch_and_sound_cues.gd` for
the input, speed, detection, noise, investigation, and hiding-distance checks.

### Multi-round Taguan

Invite at least two playmates and interact with the selected base at night.
Choose **3 rounds** or **5 rounds**, then play Maiba Taya to select the first seeker.
The first hider actually caught becomes the next round's seeker; spotting alone
does not count. If nobody is caught, the same seeker continues. Save All rescues
hiders but does not erase who was caught first for the next-seeker rule.

Between rounds, review the results and next seeker before continuing. After the
last round, review the match history and totals, then replay or return to the
barrio. Replay starts a fresh Maiba Taya selection. Returning home or being
escorted home by the Tanod cancels the match cleanly.

[Setup and results previews](docs/art/crayon/README.md#taguan-match-flow)
