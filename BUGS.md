# Bug Tracker & Outstanding Issues

## Issue Tracker Index
- [ISSUE-001: Barrio Village Playmate Home House Assignment in Headless Tests](#issue-001-barrio-village-playmate-home-house-assignment-in-headless-tests)

---

### ISSUE-001: Barrio Village Playmate Home House Assignment in Headless Tests

- **Status**: Open / In Progress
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
