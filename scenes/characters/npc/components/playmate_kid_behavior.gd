class_name PlaymateKidBehavior
extends RefCounted

## Authentic child companion behavior engine for barrio playmates in Project Kaidto.
##
## Provides anti-clustering peer separation, archetype-based formation offsets,
## environmental prop curiosity, idle look-around fidgets, and authentic 90s barrio chatter.
## Strictly <150 lines compliant.

## Calculates personal formation follow offset based on archetype personality.
static func get_archetype_offset(playmate: Node2D, to_player: Vector2) -> Vector2:
	var base_dir := -to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.DOWN
	var arch: int = playmate.get("archetype") if playmate != null else 1
	var angle_offset := 0.0
	var distance := 60.0
	match arch:
		1: angle_offset = 0.65; distance = 55.0 # Jun-jun: Eager scout, flanks slightly right-front
		2: angle_offset = 2.40; distance = 75.0 # Carlo: Relaxed trail, lags behind-left
		3: angle_offset = -0.75; distance = 62.0 # Maya: Cautious nature observer, flanks left
		_: angle_offset = float(playmate.get_instance_id() % 7) - 3.0; distance = 65.0
	return base_dir.rotated(angle_offset) * distance

## Computes repulsive anti-clustering vector away from fellow playmates.
static func get_peer_separation(playmate: Node2D, peers: Array[Node2D], min_dist: float = 40.0) -> Vector2:
	if playmate == null: return Vector2.ZERO
	var my_pos: Vector2 = playmate.global_position if (playmate.global_position != Vector2.ZERO or playmate.position == Vector2.ZERO) else playmate.position
	var separation := Vector2.ZERO
	for peer in peers:
		if peer == null or peer == playmate: continue
		var peer_pos: Vector2 = peer.global_position if (peer.global_position != Vector2.ZERO or peer.position == Vector2.ZERO) else peer.position
		var diff := my_pos - peer_pos
		var d := diff.length()
		if d > 0.01 and d < min_dist:
			separation += diff.normalized() * (min_dist - d)
	return separation.limit_length(min_dist)

## Finds the nearest curious environmental prop (bush, rock, tree) within radius.
static func find_curiosity_prop(playmate: Node2D, radius: float = 120.0) -> Node2D:
	if playmate == null: return null
	var my_pos: Vector2 = playmate.global_position if playmate.global_position != Vector2.ZERO else playmate.position
	var nearest: Node2D = null
	var min_dist_sq := radius * radius
	var candidates: Array[Node] = []
	if playmate.is_inside_tree() and playmate.get_tree() != null:
		for g in ["bushes", "props", "rocks", "trees", "houses"]: candidates.append_array(playmate.get_tree().get_nodes_in_group(g))
	var curr: Node = playmate.get_parent()
	while curr != null:
		var props_node := curr.get_node_or_null("Props")
		if props_node != null: candidates.append_array(props_node.get_children())
		for ch in curr.get_children():
			if ch.is_in_group("bushes") or ch.is_in_group("props") or ch.is_in_group("rocks") or ch.is_in_group("trees") or ch.name.begins_with("Bush") or ch.name.begins_with("Rock") or ch.name.begins_with("Tree") or ch.name.begins_with("HidingBush"):
				candidates.append(ch)
		curr = curr.get_parent()
	for node in candidates:
		if node is Node2D and node != playmate and not node.is_in_group("playmates"):
			var node_pos: Vector2 = node.global_position if node.global_position != Vector2.ZERO else node.position
			var d_sq := my_pos.distance_squared_to(node_pos)
			if d_sq < min_dist_sq and d_sq >= 400.0:
				min_dist_sq = d_sq
				nearest = node as Node2D
	return nearest

## Calculates an organic wandering spot near the player that avoids peer crowding.
static func get_ambient_wander_spot(playmate: Node2D, player_pos: Vector2, peers: Array[Node2D]) -> Vector2:
	var angle := randf() * TAU
	var dist := randf_range(48.0, 78.0)
	var candidate := player_pos + Vector2(cos(angle), sin(angle)) * dist
	return candidate + get_peer_separation(playmate, peers, 35.0)

## Triggers autonomous exploration toward a nearby prop or ambient wander spot. Returns true if inspecting a prop.
static func trigger_curiosity_wander(playmate: CharacterBody2D, player_pos: Vector2, peers: Array[Node2D]) -> bool:
	var prop := find_curiosity_prop(playmate)
	if prop != null and randf() < 0.45:
		var my_pos: Vector2 = playmate.global_position if playmate.global_position != Vector2.ZERO else playmate.position
		var prop_pos: Vector2 = prop.global_position if prop.global_position != Vector2.ZERO else prop.position
		var offset_dir := (my_pos - prop_pos).normalized() if my_pos.distance_squared_to(prop_pos) > 1.0 else Vector2.DOWN
		playmate.move_to(prop_pos + offset_dir * 30.0, false)
		return true
	playmate.move_to(get_ambient_wander_spot(playmate, player_pos, peers), false)
	return false

## Selects a new facing direction for natural idle glancing around.
static func get_random_facing(curr: Direction8.FacingDirection) -> Direction8.FacingDirection:
	var pool := [
		Direction8.FacingDirection.NORTH, Direction8.FacingDirection.SOUTH,
		Direction8.FacingDirection.EAST, Direction8.FacingDirection.WEST,
		Direction8.FacingDirection.NORTH_EAST, Direction8.FacingDirection.NORTH_WEST,
		Direction8.FacingDirection.SOUTH_EAST, Direction8.FacingDirection.SOUTH_WEST
	]
	pool.erase(curr)
	return pool.pick_random() if not pool.is_empty() else curr

## Authentic 90s Filipino childhood banter while lingering near the player.
static func get_ambient_banter(pname: String) -> String:
	match pname:
		"Jun-jun": return ["Bilisan mo naman!", "Tagal naman, tara na!", "May nahuli akong tutubi kanina!", "San tayo pupunta?"][randi() % 4]
		"Carlo": return ["Ang init naman...", "Gutom na yata ako ah.", "May kalaro kaya sa kabila?", "Pahinga muna tayo."][randi() % 4]
		"Maya": return ["Ang ganda ng mga halaman!", "Huwag kayong maingay!", "Dito muna tayo saglit.", "May narinig ako kanina!"][randi() % 4]
		_: return "Ano nang gagawin natin?"

## Quick shout when catching up after falling behind.
static func get_catchup_banter(pname: String) -> String:
	match pname:
		"Jun-jun": return "Hoy hintayin mo 'ko!"
		"Carlo": return "Sandali lang, ang bilis mo naman!"
		"Maya": return "Teka, huwag n'yo 'kong iwan!"
		_: return "Hintay!"

## Dialogue when inspecting a curious environment prop.
static func get_inspection_banter(pname: String) -> String:
	match pname:
		"Jun-jun": return ["Uy, ano kayang meron dito?", "Baka may gagamba!", "Silipin ko lang 'to!"][randi() % 3]
		"Carlo": return ["Titingnan ko 'tong bato...", "May butiki yata rito.", "Sandali lang, may tinitingnan ako."][randi() % 3]
		"Maya": return ["Ang ganda ng halaman na 'to!", "Pwedeng taguan 'to mamaya!", "Uy, may paruparo!"][randi() % 3]
		_: return "Ano kaya 'to?"

## Discovers all peer playmates in the scene tree or ancestor containers.
static func find_peer_playmates(playmate: Node2D) -> Array[Node2D]:
	var list: Array[Node2D] = []
	if playmate == null: return list
	if playmate.is_inside_tree() and playmate.get_tree() != null:
		for n in playmate.get_tree().get_nodes_in_group("playmates"):
			if n != playmate and n is Node2D and not list.has(n): list.append(n as Node2D)
	var curr := playmate.get_parent()
	while curr != null:
		for ch in curr.get_children():
			if ch != playmate and ch is Node2D and ch.has_node("PlaymateInteractor") and not list.has(ch): list.append(ch as Node2D)
		curr = curr.get_parent()
	return list

## Finds the active TaguanBaseSpot designated as the active base across groups or ancestors.
static func find_active_base(context: Node) -> Node2D:
	if context == null: return null
	if context.is_inside_tree() and context.get_tree() != null:
		for s in context.get_tree().get_nodes_in_group("taguan_base_spots"):
			if s.get("is_active_base"): return s as Node2D
	var curr := context.get_parent()
	while curr != null:
		for ch in curr.get_children():
			if ch.is_in_group("taguan_base_spots") and ch.get("is_active_base"): return ch as Node2D
			if ch.name == "Props":
				for p in ch.get_children():
					if p.get("is_active_base"): return p as Node2D
		curr = curr.get_parent()
	return null
