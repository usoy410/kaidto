# Kaidto

A 2D Isometric / Top-Down game developed with **Godot 4.7**.

---

## 📁 Project Architecture & Directory Structure

The project follows the official Godot 4 best practices and GDQuest modular design standards, providing a clean separation between art assets, scenes, scripts, and source materials.

```
res://
├── assets/
│   ├── raw/                              # Source & unimported artwork (e.g., .aseprite, master PSDs)
│   │   └── test_isometric_ground.aseprite
│   └── sprites/                          # In-game textures & sprites
│       ├── characters/
│       │   └── player/                   # 8-directional player character spritesheets
│       │       └── character_1_idle_spritesheet.png
│       ├── environment/                  # World terrain and nature tilesets
│       │   ├── terrain/                  # Ground tiles (grass, dirt, isometric tiles)
│       │   └── tilesets/                 # Prop and environment tilesets (tilesets1.png)
│       └── objects/                      # World structure sprites
│           └── buildings/                # Houses & sari-sari stores (house1.png, house2.png)
├── scenes/
│   ├── characters/
│   │   └── player/                       # Player character scene and controller
│   │       ├── player.gd
│   │       ├── player.gd.uid
│   │       └── player.tscn
│   ├── objects/                          # Modular Y-sorted interactive world props
│   │   ├── bushes/                       # Hiding bushes with Taguan stealth fade
│   │   │   ├── hiding_bush.gd
│   │   │   └── hiding_bush.tscn
│   │   ├── house/                        # Bahay Kubo with foundation collision & roof Y-sort
│   │   │   ├── house.gd
│   │   │   └── house.tscn
│   │   ├── rocks/                        # Rock obstacles with ground base collision
│   │   │   ├── rock.gd
│   │   │   └── rock.tscn
│   │   └── trees/                        # Canopy trees with trunk collision & Y-sort
│   │       ├── tree_large.gd
│   │       └── tree_large.tscn
│   ├── ui/
│   │   └── hud/                          # Retro barrio HUD widgets
│   │       ├── day_night_hud.gd
│   │       └── day_night_hud.tscn
│   └── world/
│       ├── barrio_map/                   # Isometric level maps
│       │   └── barrio_map.tscn
│       └── day_night_cycle/              # Atmospheric lighting & curfew manager
│           ├── day_night_cycle.gd
│           └── day_night_cycle.tscn
├── .agent.md                             # AI agent project manifest and task ledger
├── icon.svg                              # Project logo
└── project.godot                         # Godot engine project configuration
```

---

## 🎮 Controls

The player controller supports both keyboard layouts and gamepad controllers out of the box:

| Action | Primary Key (WASD) | Secondary Key (Arrows) | Gamepad |
| :--- | :--- | :--- | :--- |
| **Move Up** | <kbd>W</kbd> | <kbd>↑</kbd> | D-Pad Up / Left Stick Up |
| **Move Down** | <kbd>S</kbd> | <kbd>↓</kbd> | D-Pad Down / Left Stick Down |
| **Move Left** | <kbd>A</kbd> | <kbd>←</kbd> | D-Pad Left / Left Stick Left |
| **Move Right** | <kbd>D</kbd> | <kbd>→</kbd> | D-Pad Right / Left Stick Right |
| **Sprint** | <kbd>Shift</kbd> | — | Button B / Left Stick Click |
| **Toggle Flashlight** | <kbd>F</kbd> | — | Button Y / Button X |
| **Advance Time (+1 Hour)** | <kbd>T</kbd> | — | — |
| **Jump to Curfew Eve (5:55 PM)** | <kbd>C</kbd> | — | — |
| **Jump to Night (9:00 PM)** | <kbd>N</kbd> | — | — |
| **Pause / Resume Clock** | <kbd>P</kbd> | — | — |

---

## ⚙️ Player Controller Features (`player.gd`)

The `Player` character (`CharacterBody2D`) is powered by [`player.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/player/player.gd):

- **Top-Down 2D Physics**: Completely eliminates gravity and platformer jump mechanics in favor of smooth ground-plane movement.
- **Full 8-Directional Movement & Facing**: Inputs are resolved into 8 equal 45-degree angular sectors (East, South-East, South, South-West, West, North-West, North, North-East), preserving diagonal orientation when moving and idling.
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
  - **Equippable & Toggleable Flashlight**: State machine (`flashlight_equipped`, `flashlight_on`) allowing the flashlight to be equipped/unequipped (via code/inventory) and toggled on/off with <kbd>F</kbd> or Gamepad.
  - **8-Directional Beam Aiming**: The flashlight beam pivots around the character's hand/torso and smoothly rotates (`lerp_angle`) to illuminate the direction the player is facing.

### Inspector Configuration

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `speed` | `float` | `120.0` | Normal walking speed in pixels per second. |
| `acceleration` | `float` | `900.0` | Rate of acceleration when speeding up or turning. |
| `friction` | `float` | `1200.0` | Rate of deceleration when releasing movement keys. |
| `sprint_speed` | `float` | `200.0` | Movement speed while holding <kbd>Shift</kbd> or gamepad sprint button. |
| `diagonal_buffer_time` | `float` | `0.12` | Buffer window (seconds) to preserve diagonal facing when releasing movement keys. |
| `snap_to_8_directions` | `bool` | `false` | When true, snaps analog stick movement vector to 8 discrete angles. |
| `isometric_controls` | `bool` | `false` | When true, aligns input vector to 2:1 isometric ground grid. |
| `flashlight_equipped` | `bool` | `true` | Whether the flashlight is equipped in the player's inventory/hands. |
| `flashlight_on` | `bool` | `true` | Whether the flashlight beam is currently illuminated. |
| `flashlight_color` | `Color` | `Color(1, 0.94, 0.78, 1)` | Realistic nocturnal flashlight beam color tint. |
| `smooth_flashlight_rotation` | `bool` | `true` | When true, smoothly sweeps the beam cone towards the facing direction. |
| `flashlight_rotation_speed` | `float` | `18.0` | Angular interpolation speed for the flashlight beam. |
| `circle_light_enabled` | `bool` | `true` | Whether the ambient ground circle light around the player's feet is enabled. |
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
- **Taguan (Hide & Seek) Stealth Bushes (`hiding_bush.gd`)**:
  - Functions as an interactive concealment zone (`Area2D`).
  - Smoothly interpolates opacity to `0.65` on entry so the player can see their position while remaining concealed, and emits `player_hidden(bool)` for seeker AI.
- **TileSet Scene Collection**: `TileSet_w1d0y` includes a `TileSetScenesCollectionSource` containing the modular scenes, enabling level designers to paint trees, bushes, and rocks directly onto the map using the TileMap editor.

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

## 📟 Retro Barrio HUD (`day_night_hud.gd`)

A cozy, pixel-styled HUD widget (`CanvasLayer`) rendered in the top corner of the screen:

- **Clock & Day Counter**: Displays `Araw 1 • Lunes` and 12-hour formatted time (`01:00 PM`).
- **Atmospheric Period Pill**: Displays period badge with matching emoji and Tagalog stage (`🌤️ Hapon`, `🌇 Dapit-hapon`, `🔔 Orasyon`, `🌙 Gabi`, `🌅 Bukang-liwayway`).
- **Angelus Curfew Banner Toast**: Animated popup notification that slides in at 6:00 PM:
  > *"🔔 6:00 PM — ORASYON! Tumunog na ang kampana! Umuwi na sa bahay bago mag-curfew."*
- **Developer Debug Shortcuts**:
  - <kbd>T</kbd>: Advance 1 hour.
  - <kbd>C</kbd>: Jump to 5:55 PM (Curfew eve) to test curfew bells and transition.
  - <kbd>N</kbd>: Jump to 9:00 PM (Night).
  - <kbd>P</kbd>: Pause / Resume time flow.

---

## 🚀 Running the Project

Open the project in **Godot 4.7+** or execute via CLI:

```bash
# Run main scene
godot --scene res://scenes/world/barrio_map/barrio_map.tscn

# Or launch Godot editor
godot --editor
```
