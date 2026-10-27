class_name PlaymateKidBehavior
extends RefCounted

## Child companion behavior: peer separation, archetype offsets, sound/prop curiosity, and banter (<150 lines).

## Calculates personal formation follow offset based on archetype personality.
static func get_archetype_offset(playmate: Node2D, to_player: Vector2) -> Vector2:
	var base_dir := -to_player.normalized() if to_player.length_squared() > 1.0 else Vector2.DOWN
	var arch: int = playmate.get("archetype") if playmate != null else 1
	var angle_offset := 0.0; var distance := 60.0
	match arch:
		1: angle_offset = 0.65; distance = 55.0 # Jun-jun: Eager scout, flanks slightly right-front
		2: angle_offset = 2.40; distance = 75.0 # Carlo: Relaxed trail, lags behind-left
		4: angle_offset = -2.0; distance = 85.0 # Carla: curious twin, follows at the right rear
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
		if d > 0.01 and d < min_dist: separation += diff.normalized() * (min_dist - d)
	return separation.limit_length(min_dist)

## Computes Barkada flocking force (Separation + Heading Alignment) for companion group travel.
static func get_barkada_flocking(playmate: Node2D, leader: Node2D, peers: Array[Node2D]) -> Vector2:
	var force := get_peer_separation(playmate, peers, 38.0)
	if leader != null and "velocity" in leader and leader.velocity is Vector2 and (leader.velocity as Vector2).length_squared() > 100.0:
		force += (leader.velocity as Vector2).normalized() * 10.0
	return force

## Finds a curious environmental prop (bush, rock, tree, house, footstep sound cue) within radius.
static func find_curiosity_prop(playmate: Node2D, radius: float = 380.0) -> Node2D:
	if playmate == null: return null
	var my_pos: Vector2 = playmate.global_position if playmate.global_position != Vector2.ZERO else playmate.position
	var min_dist_sq := radius * radius
	var candidates: Array[Node] = []
	if playmate.is_inside_tree() and playmate.get_tree() != null:
		for g in ["footstep_cues", "bushes", "props", "rocks", "trees", "houses"]: candidates.append_array(playmate.get_tree().get_nodes_in_group(g))
	var curr: Node = playmate.get_parent()
	while curr != null:
		var props_node := curr.get_node_or_null("Props")
		if props_node != null: candidates.append_array(props_node.get_children())
		for ch in curr.get_children():
			if ch.is_in_group("footstep_cues") or ch.is_in_group("bushes") or ch.is_in_group("props") or ch.is_in_group("rocks") or ch.is_in_group("trees") or ch.is_in_group("houses") or ch.name.begins_with("Bush") or ch.name.begins_with("Rock") or ch.name.begins_with("Tree") or ch.name.begins_with("HidingBush") or ch.name.begins_with("House"):
				if not candidates.has(ch): candidates.append(ch)
		curr = curr.get_parent()
	var sound_cues: Array[Node2D] = []; var props: Array[Node2D] = []
	for node in candidates:
		if node is Node2D and node != playmate and not node.is_in_group("playmates"):
			var n_pos: Vector2 = node.global_position if node.global_position != Vector2.ZERO else node.position
			var d_sq := my_pos.distance_squared_to(n_pos)
			if d_sq < min_dist_sq and d_sq >= 400.0:
				if node.is_in_group("footstep_cues"): sound_cues.append(node as Node2D)
				elif not props.has(node): props.append(node as Node2D)
	if not sound_cues.is_empty():
		sound_cues.sort_custom(func(a: Node2D, b: Node2D) -> bool: return my_pos.distance_squared_to(a.global_position) < my_pos.distance_squared_to(b.global_position))
		return sound_cues[0]
	return props.pick_random() if not props.is_empty() else null

## Calculates an organic wandering spot near the player that avoids peer crowding.
static func get_ambient_wander_spot(playmate: Node2D, player_pos: Vector2, peers: Array[Node2D]) -> Vector2:
	var angle := randf() * TAU
	var dist := randf_range(48.0, 78.0)
	var candidate := player_pos + Vector2(cos(angle), sin(angle)) * dist
	return candidate + get_peer_separation(playmate, peers, 35.0)

## Triggers autonomous exploration toward a nearby prop or ambient wander spot. Returns true if inspecting a prop.
static func trigger_curiosity_wander(playmate: CharacterBody2D, player_pos: Vector2, peers: Array[Node2D]) -> bool:
	var prop := find_curiosity_prop(playmate)
	if prop != null and randf() < 0.65:
		if prop.is_in_group("footstep_cues"):
			playmate.move_to(prop.global_position if prop.global_position != Vector2.ZERO else prop.position, false); return true
		var prop_pos := prop.global_position if prop.global_position != Vector2.ZERO else prop.position
		var my_pos := playmate.global_position if playmate.global_position != Vector2.ZERO else playmate.position
		var diff := my_pos - prop_pos; var dir := diff.normalized() if diff.length_squared() > 1.0 else Vector2.DOWN
		var target: Vector2 = (prop.get_front_door_position() + Vector2(0.0, 16.0)) if prop.has_method("get_front_door_position") else (prop_pos + dir * 48.0)
		playmate.move_to(target, false); return true
	playmate.move_to(get_ambient_wander_spot(playmate, player_pos, peers), false); return false

## Selects a new facing direction for natural idle glancing around.
static func get_random_facing(curr: Direction8.FacingDirection) -> Direction8.FacingDirection:
	var pool := [0, 1, 2, 3, 4, 5, 6, 7]; pool.erase(int(curr))
	return (pool.pick_random() if not pool.is_empty() else int(curr)) as Direction8.FacingDirection

## Authentic 90s Filipino childhood banter while lingering near the player.
static func get_ambient_banter(pname: String) -> String:
	match pname:
		"Jun-jun": return ["Bilisan mo naman!", "Tagal naman, tara na!", "May nahuli akong tutubi kanina!", "San tayo pupunta?"][randi() % 4]
		"Carlo": return ["Ang init naman...", "Gutom na yata ako ah.", "May kalaro kaya sa kabila?", "Pahinga muna tayo."][randi() % 4]
		"Carla": return ["Carlo, tara na!", "Doon tayo maglaro!", "Sabay tayo!", "Ako naman ang susunod!"][randi() % 4]
		"Maya": return ["Ang ganda ng mga halaman!", "Huwag kayong maingay!", "Dito muna tayo saglit!", "May narinig ako kanina!"][randi() % 4]
	return "Ano nang gagawin natin?"

## Quick shout when catching up after falling behind.
static func get_catchup_banter(pname: String) -> String:
	match pname:
		"Jun-jun": return "Hoy hintayin mo 'ko!"
		"Carlo": return "Sandali lang, ang bilis mo naman!"
		"Carla": return "Carlo, hintayin mo ako!"
		"Maya": return "Teka, huwag n'yo 'kong iwan!"
	return "Hintay!"

## Dialogue when inspecting a curious environment prop.
static func get_inspection_banter(pname: String) -> String:
	match pname:
		"Jun-jun": return ["Uy, ano kayang meron dito?", "Baka may gagamba!", "Silipin ko lang 'to!"][randi() % 3]
		"Carlo": return ["Titingnan ko 'tong bato...", "May butiki yata rito.", "Sandali lang, may tinitingnan ako."][randi() % 3]
		"Carla": return ["Uy, tingnan mo ito!", "Carlo, may nakita ako!", "Dito kaya ako magtago?"][randi() % 3]
		"Maya": return ["Ang ganda ng halaman na 'to!", "Pwedeng taguan 'to mamaya!", "Uy, may paruparo!"][randi() % 3]
	return "Ano kaya 'to?"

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
	if context == null or not context.is_inside_tree() or context.get_tree() == null: return null
	for s in context.get_tree().get_nodes_in_group("taguan_base_spots"):
		if s.get("is_active_base"): return s as Node2D
	return null

## Finds the assigned resident house for the given playmate name.
static func find_assigned_house(context: Node, pname: String) -> Node2D:
	if context == null: return null
	var target := pname
	if target.is_empty() and context.get_parent() != null:
		target = str(context.get_parent().get("playmate_name"))
	if target.is_empty(): return null
	var houses: Array[Node] = []
	if context.is_inside_tree() and context.get_tree() != null:
		for house in context.get_tree().get_nodes_in_group("houses"):
			if not houses.has(house): houses.append(house)
	if houses.is_empty():
		var curr: Node = context
		var top: Node = context
		while curr != null:
			top = curr
			for ch in curr.get_children():
				if (ch.is_in_group("houses") or ch.name.begins_with("House")) and not houses.has(ch): houses.append(ch)
			curr = curr.get_parent()
		if top != context:
			for ch in top.find_children("*", "Node2D", true, false):
				if (ch.is_in_group("houses") or ch.name.begins_with("House")) and not houses.has(ch): houses.append(ch)
	for house in houses:
		if house is Node2D:
			var owner := str(house.get("house_owner"))
			if owner == target or owner.replace("-", "").nocasecmp_to(target.replace("-", "")) == 0:
				return house as Node2D
	return null
