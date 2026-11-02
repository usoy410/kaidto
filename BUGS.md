# Bug Tracker & Outstanding Issues

## Issue Tracker Index
- [ISSUE-001: Barrio Village Playmate Home House Assignment in Headless Tests](#issue-001-barrio-village-playmate-home-house-assignment-in-headless-tests)
- [ISSUE-002: Barrio Map Editor Viewport Discrepancy (WYSIWYG Mismatch with Runtime Procedural Environment)](#issue-002-barrio-map-editor-viewport-discrepancy-wysiwyg-mismatch-with-runtime-procedural-environment)

---

### ISSUE-001: Barrio Village Playmate Home House Assignment in Headless Tests

- **Status**: Resolved
- **Priority**: High
- **Category**: NPC AI / Scene Tree Lifecycle
- **Branch**: `feat/barrio-village-and-npc-roaming`
- **Related Files**:
  - [`scenes/characters/npc/components/playmate_wander_controller.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/npc/components/playmate_wander_controller.gd)
  - [`scenes/characters/npc/components/playmate_kid_behavior.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/npc/components/playmate_kid_behavior.gd)
  - [`scenes/characters/npc/playmate.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/characters/npc/playmate.gd)
  - [`scenes/world/barrio_map/barrio_map.tscn`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/barrio_map/barrio_map.tscn)
  - [`test/test_barrio_village_roaming.gd`](file:///home/usoy/Documents/GameProjects/kaidto/test/test_barrio_village_roaming.gd)

#### Problem Description
During headless test execution of [`test/test_barrio_village_roaming.gd`](file:///home/usoy/Documents/GameProjects/kaidto/test/test_barrio_village_roaming.gd#L50):
```gdscript
assert(junjun.wander_controller.assigned_house != null, "Jun-jun should have an assigned home house")
```
The assertion fails because `junjun.wander_controller.assigned_house` evaluates to `null`.

#### Root Cause Analysis
1. **Scene Tree Lifecycle & Initialization Order**:
   - In Godot, when `barrio_map.tscn` is instantiated and added to the root in headless tests (`root.add_child(map)`), child `_ready()` functions execute bottom-up.
   - `PlaymateWanderController` runs its `_ready()` method before its sibling and ancestor nodes finish populating groups or before `playmate.playmate_name` / `archetype` properties are fully synced.
   - When `_assign_home_house()` executes via `PlaymateKidBehavior.find_assigned_house(self, pname)`, the `houses` group nodes (`House`, `House2`, `House3`, etc.) may not yet be registered in the tree's group table or the context search through ancestors fails because `PlaymateWanderController`'s ancestor is `Playmates` (a sibling container of the houses under `barrio_map`).
2. **Context Hierarchy**:
   - `barrio_map` has children:
     - `House` (owner: `"Jun-jun"`)
     - `House2` (owner: `"Carlo"`)
     - `House3` (owner: `"Maya"`)
     - `Playmates/Junjun/PlaymateWanderController`
   - In `PlaymateKidBehavior.find_assigned_house(context, pname)`, the ancestor loop walks `context.get_parent()`:
     - `PlaymateWanderController` -> `Junjun` -> `Playmates` -> `barrio_map`.
     - In headless mode without a process frame or physics frame tick, `tree.get_nodes_in_group("houses")` may return empty if group registration was not flushed, or the traversal only inspects direct children of ancestors without deep recursion.

#### Verified Features That Already Work
- [x] 5 Barrio houses placed in `barrio_map.tscn` with owners assigned (`Jun-jun`, `Carlo`, `Maya`).
- [x] House doors offset and `get_front_door_position()` functional on `House`.
- [x] `PlaymateKidBehavior` unit tests pass (`test/test_playmate_kid_behavior.gd` -> 7/7 tests passed).
- [x] Long duration roaming logic (up to 55s per leg) implemented in `PlaymateWanderController`.
- [x] NPC obstacle avoider, anti-clustering separation, and curiosity prop inspection implemented.
- [x] File line limit strictly maintained (< 150 lines for all modified components).

#### Action Plan When Resuming
1. In `PlaymateKidBehavior.find_assigned_house(context, pname)`:
   - Implement recursive or top-level tree search across root / map children so that sibling containers (e.g., houses under `barrio_map` when called from `Playmates/Junjun/PlaymateWanderController`) are discovered reliably.
2. Ensure `_assign_home_house()` is also triggered on first `_physics_process` or when `assigned_house == null` during target leg selection if tree wasn't ready at `_ready()`.
3. Verify test passes via `godot -s test/test_barrio_village_roaming.gd --headless`.


---

### ISSUE-002: Barrio Map Editor Viewport Discrepancy (WYSIWYG Mismatch with Runtime Procedural Environment)

- **Status**: Open
- **Priority**: Medium
- **Category**: Level Design / Tooling / Environment
- **Branch**: `main`
- **Related Files**:
  - [`scenes/world/barrio_map/barrio_map.tscn`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/barrio_map/barrio_map.tscn)
  - [`scenes/world/barrio_map/crayon_ground.tscn`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/barrio_map/crayon_ground.tscn)
  - [`scenes/world/environment/village_paths.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/village_paths.gd)
  - [`scenes/world/environment/barrio_border.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/barrio_border.gd)
  - [`scenes/world/environment/barrio_lighting.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/barrio_lighting.gd)
  - [`scenes/world/environment/barrio_atmosphere.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/barrio_atmosphere.gd)

#### Problem Description
When opening `scenes/world/barrio_map/barrio_map.tscn` in the Godot 2D scene editor, developers see:
1. An isometric diamond grid with a crude, blocky cross of brown dirt tiles (`dirt_v001.png`) over grass tiles (`grass_v001.png`).
2. An empty void around the diamond perimeter (no outer forest, boundary trees, bushes, or creek).
3. No dirt paths connecting the houses or loop.
4. No street lamp posts or lanterns.
5. No grounded prop/character drop shadows.

However, when launching the game (or running tests/previews), the rendered scene looks radically different (and is the intended visual layout):
- All blocky dirt tiles disappear into solid grass.
- Smooth, curved crayon-textured `Line2D` ribbon paths appear for the central loop and each house approach.
- A lush forest border with surrounding trees, shrubs, and a southeastern animated creek surrounds the island.
- Wooden street lamp posts and porch lights appear along the path posts.
- Ground drop shadows ground every tree, house, and kid.

#### Root Cause Analysis
1. **Procedural Generation at Runtime**:
   The intended visual layout is created purely in GDScript during `_ready()` calls when the game executes:
   - [`scenes/world/environment/village_paths.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/village_paths.gd) erases all dirt cells from `isometric_base` at runtime (`for cell in ground.get_used_cells(): ground.set_cell(cell, 0, Vector2i.ZERO)`) and procedurally instantiates `Line2D` nodes for the village loop and house approaches.
   - [`scenes/world/environment/barrio_border.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/barrio_border.gd) dynamically generates the extended background polygon, decorative forest floor tilemap, perimeter trees, and water shader creek.
   - [`scenes/world/environment/barrio_lighting.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/barrio_lighting.gd) dynamically spawns lamp posts (`lane_pole_v001.png`) and kerosene lanterns at runtime.
   - [`scenes/world/environment/barrio_atmosphere.gd`](file:///home/usoy/Documents/GameProjects/kaidto/scenes/world/environment/barrio_atmosphere.gd) dynamically adds drop shadows and particle leaves at runtime.
2. **Missing `@tool` / Editor Previews**:
   None of these environment scripts (`VillagePaths`, `BarrioBorder`, `BarrioLighting`, `BarrioAtmosphere`) are marked with `@tool`. As a result, the Godot 2D editor does not execute any of their building logic.
3. **Stale TileMapLayer Data**:
   `scenes/world/barrio_map/crayon_ground.tscn` has the legacy blocky cross of dirt tiles baked into its `tile_map_data`. Because `VillagePaths` overwrote it on `_ready()`, nobody cleaned up the static `.tscn` data, leaving the editor displaying outdated tile art.

#### Action Plan
1. **Clean up `crayon_ground.tscn` Base TileMapLayer**:
   - Update `crayon_ground.tscn` so that all cells in `isometric_base` are painted with grass tile `(0, 0, Vector2i.ZERO)`. This eliminates the outdated blocky cross in the editor and matches what `VillagePaths` forces at runtime anyway.
2. **Support Editor Preview (WYSIWYG)**:
   - Make `village_paths.gd` a `@tool` script (or bake the Line2Ds / Path2Ds as editor-visible nodes) so the path ribbons render directly in the 2D editor.
   - Provide `@tool` preview capability or static editor representations for `BarrioLighting` lamp posts and `BarrioBorder` outer decorations so designers can see accurate context when placing props, houses, and actors.
   - Ensure `@tool` preview scripts properly clean up runtime-generated transient preview nodes during save or tree exit to avoid scene serialization churn.
3. **Automated Verification**:
   - Run `godot -s test/test_barrio_routes.gd --headless`
   - Run `godot -s test/test_barrio_lighting.gd --headless`
   - Run `godot -s test/test_compact_barrio_layout.gd --headless`
