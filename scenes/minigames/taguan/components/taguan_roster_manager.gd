class_name TaguanRosterManager
extends RefCounted

## Manages participants, hider rosters, caught/saved states, and sideline slots.
##
## Offloads Taguan roster state machine and the cultural "Save All!" resolution (<150 lines).

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")

## Emitted when a hider reaches the base tree and saves themselves.
signal hider_saved(hider: Node2D, is_save_all: bool)

## Emitted when a hider is caught and "Bong-ed" by the Seeker.
signal hider_caught(hider: Node2D)

## The currently designated Seeker (Taya).
var taya: Node2D = null

## All registered hiders participating in the current match.
var hiders: Array[Node2D] = []

## Hiders who have successfully tagged the base and saved themselves.
var saved_hiders: Array[Node2D] = []

## Hiders who have been spotted and caught.
var caught_hiders: Array[Node2D] = []

## Playmates who have accepted an invitation to join the Taguan match.
var invited_playmates: Array[Node2D] = []

## Hiders spotted by the Seeker racing to base ("remembered" targets).
var spotted_hiders: Array[Node2D] = []

## Hider currently being actively pursued to the base by the Seeker (for backward compatibility).
var current_chase_target: Node2D:
	get: return spotted_hiders[0] if not spotted_hiders.is_empty() else null
	set(value):
		if value == null:
			spotted_hiders.clear()
		elif not spotted_hiders.has(value):
			spotted_hiders.append(value)


## Initializes roster for a new round.
func setup(chosen_taya: Node2D, participants: Array[Node2D]) -> void:
	taya = chosen_taya
	hiders.clear()
	saved_hiders.clear()
	caught_hiders.clear()
	spotted_hiders.clear()

	for p in participants:
		if p != taya and p != null:
			hiders.append(p)


## Computes safe sideline waiting slot coordinates on the side of the active base.
## Caught friends stand on the East sideline (+95px), Saved friends stand on the West sideline (-95px).
func get_sideline_position(base_pos: Vector2, is_caught: bool, slot_index: int) -> Vector2:
	var x_offset := 95.0 if is_caught else -95.0
	var y_offset := -28.0 + (slot_index * 32.0)
	var x_stagger := (slot_index % 2) * 16.0 * (1.0 if is_caught else -1.0)
	return base_pos + Vector2(x_offset + x_stagger, y_offset)


## Saves a hider and executes the cultural "Save All!" rule if applicable.
func save_hider(hider: Node2D, base_pos: Vector2) -> Dictionary:
	saved_hiders.append(hider)
	spotted_hiders.erase(hider)
	if hider is PlaymateScript:
		hider.taguan_state = PlaymateScript.TaguanState.SAVED
		var slot_idx: int = saved_hiders.size() - 1
		_move_to_sideline(hider, base_pos, false, slot_idx)
		hider.facing_direction = Direction8.FacingDirection.EAST

	var remaining := get_remaining_count()
	var is_save_all := (remaining == 0 and caught_hiders.size() > 0 and saved_hiders.size() == 1)

	if is_save_all:
		# Save All frees all previously caught friends!
		for caught in caught_hiders:
			if caught is PlaymateScript:
				caught.taguan_state = PlaymateScript.TaguanState.SAVED
			saved_hiders.append(caught)
		caught_hiders.clear()
		for i in range(saved_hiders.size()):
			var sh = saved_hiders[i]
			if sh is PlaymateScript:
				_move_to_sideline(sh, base_pos, false, i)
				sh.facing_direction = Direction8.FacingDirection.EAST

	hider_saved.emit(hider, is_save_all)
	return {"is_save_all": is_save_all, "remaining": get_remaining_count()}


## Catches a hider and sends them to the East sideline waiting slots.
func catch_hider(hider: Node2D, base_pos: Vector2) -> void:
	caught_hiders.append(hider)
	spotted_hiders.erase(hider)

	if hider is PlaymateScript:
		hider.taguan_state = PlaymateScript.TaguanState.CAUGHT
		var slot_idx: int = caught_hiders.size() - 1
		_move_to_sideline(hider, base_pos, true, slot_idx)
		hider.facing_direction = Direction8.FacingDirection.WEST

	hider_caught.emit(hider)


## Returns count of active un-resolved hiders.
func get_remaining_count() -> int:
	return hiders.size() - (saved_hiders.size() + caught_hiders.size())


## Checks if all participants have finished (saved or caught).
func is_all_resolved() -> bool:
	return (saved_hiders.size() + caught_hiders.size()) >= hiders.size()


## Keep east/west waiting slots, shifting along the sideline to avoid solid props.
func _move_to_sideline(hider: Node2D, base: Vector2, is_caught: bool, index: int) -> void:
	var desired := get_sideline_position(base, is_caught, index)
	var space := hider.get_world_2d().direct_space_state if hider.is_inside_tree() else null
	var exclude: Array[RID] = [hider.get_rid()]
	for offset in [0, 32, -32, 64, -64, 96, -96, 128, -128, 192, -192, 256, -256]:
		var point := desired + Vector2(0, offset)
		var occupied := false
		for peer in saved_hiders + caught_hiders:
			if peer != hider and peer is PlaymateScript and point.distance_to(peer.target_position) < 28.0:
				occupied = true
		if not occupied and not PlaymatePathPlanner.find_path(hider.global_position, point, space, exclude).is_empty():
			hider.move_to(point, false)
			return
	hider.stop_movement()
