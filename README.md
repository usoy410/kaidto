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
│       │   └── player/                   # 4-directional player character sprite sheets
│       │       ├── east/  (idle, walk)
│       │       ├── north/ (idle, walk)
│       │       ├── south/ (idle, walk)
│       │       └── west/  (idle, walk)
│       └── environment/                  # World tilesets and ground textures
│           ├── ground.png
│           └── isometric_grass.png
├── scenes/
│   ├── characters/
│   │   └── player/                       # Player character scene and controller
│   │       ├── player.gd
│   │       ├── player.gd.uid
│   │       └── player.tscn
│   └── world/
│       └── barrio_map/                   # Isometric level maps
│           └── barrio_map.tscn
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
| **Sprint** | <kbd>Shift</kbd> | — | — |

---

## ⚙️ Player Controller Features (`player.gd`)

The `Player` character (`CharacterBody2D`) is powered by [`player.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/player/player.gd):

- **Top-Down 2D Physics**: Completely eliminates gravity and platformer jump mechanics in favor of smooth ground-plane movement.
- **Normalized Vector Movement**: Diagonal input is automatically normalized to prevent the $\sqrt{2} \approx 1.414\times$ speed exploit.
- **Inertia & Smooth Game Feel**: Movement features acceleration and friction curves via `Vector2.move_toward`, providing satisfying responsiveness without abrupt visual snapping.
- **Directional Animation State Machine**: Dynamically evaluates the dominant axis of movement and automatically updates between `east`, `north`, `south`, and `west` directions for both `walk` and `idle` states. The last facing direction is preserved when the player stops moving.
- **Camera Follow**: Equipped with a smoothed [`Camera2D`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/player/player.tscn) child node that glides along with the character.
- **Optional Isometric Projection**: An inspector toggle (`isometric_controls`) allows switching between intuitive screen-space movement (W = Up) and 45-degree isometric tile alignment.

### Inspector Configuration

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `speed` | `float` | `220.0` | Normal walking speed in pixels per second. |
| `acceleration` | `float` | `1400.0` | Rate of acceleration when speeding up or turning. |
| `friction` | `float` | `1200.0` | Rate of deceleration when releasing movement keys. |
| `sprint_speed` | `float` | `340.0` | Movement speed while holding <kbd>Shift</kbd>. |
| `isometric_controls` | `bool` | `false` | When true, aligns input vector to 2:1 isometric ground grid. |

---

## 🚀 Running the Project

Open the project in **Godot 4.7+** or execute via CLI:

```bash
# Run main scene
godot --scene res://scenes/world/barrio_map/barrio_map.tscn

# Or launch Godot editor
godot --editor
```
