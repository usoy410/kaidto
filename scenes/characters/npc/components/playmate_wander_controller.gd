class_name PlaymateWanderController
extends PlaymateWanderContext

## Purposive companion travel, village tour itinerary, anti-clustering, and child AI (<150 lines).
const PlaymateItineraryPlanner = preload("res://scenes/characters/npc/components/playmate_itinerary_planner.gd")

@export var min_dwell_duration: float = 3.0
@export var max_dwell_duration: float = 5.5
@export var patrol_locations: Array[Vector2]:
	get: return itinerary_planner.patrol_locations
	set(v): itinerary_planner.set_custom_itinerary(v)

var itinerary_planner: PlaymateItineraryPlanner = PlaymateItineraryPlanner.new()
var _ambient_delta := 0.0
var party_following := false
var _dwell_timer: float = 0.0
var _is_dwelling: bool = false
var _curiosity_pause_timer: float = 0.0

func _on_playmate_stuck() -> void:
	if party_following or playmate == null or not is_physics_processing() or playmate.get("taguan_state") != 0: return
	_wander_timer = 0.5
	_is_dwelling = false
	_pick_next_exploration_leg()
func _physics_process(delta: float) -> void:
	if party_following or _ensure_playmate() == null or playmate.get("taguan_state") != 0: return
	if GraphicsProfile.adaptive_active and not playmate.is_invited and not _is_inviting_peer and not GraphicsProfile.near_camera(playmate,250):
		_ambient_delta += delta
		if _ambient_delta < GraphicsProfile.activity_interval(): return
		delta = _ambient_delta
	_ambient_delta = 0.0
	if not _house_resolved:
		_assign_home_house()
		_house_resolved = true
	if _is_inviting_peer: _process_peer_invitation()
	elif playmate.get("is_invited"): _process_invited_behavior(delta)
	else: _process_uninvited_behavior(delta)
func _process_uninvited_behavior(delta: float) -> void:
	if _ensure_playmate() == null: return
	var player := NodeUtils.find_player(self)
	if player != null:
		var to_p := _get_pos(player) - _get_pos(playmate)
		if to_p.length() <= near_player_pause_distance or _check_player_bump(player):
			is_paused_near_player = true; if playmate.has_target: playmate.stop_movement()
			if to_p.length_squared() > 1.0: playmate.facing_direction = Direction8.from_vector(to_p)
			return
		elif to_p.length() > near_player_pause_distance + 15.0 and is_paused_near_player:
			is_paused_near_player = false
			var cur := itinerary_planner.peek_current_destination()
			if cur != Vector2.ZERO and not _is_dwelling: playmate.move_to(cur, false)
	if is_paused_near_player: return
	if not playmate.has_target:
		if not _is_dwelling:
			_is_dwelling = true; _dwell_timer = randf_range(min_dwell_duration, max_dwell_duration); _fidget_timer = randf_range(1.5, 2.8); itinerary_planner.record_visit(_get_pos(playmate))
		_fidget_timer -= delta; if _fidget_timer <= 0.0: _fidget_timer = randf_range(1.8, 3.5); playmate.facing_direction = PlaymateKidBehavior.get_random_facing(playmate.facing_direction)
		_dwell_timer -= delta; if _dwell_timer <= 0.0: _is_dwelling = false; _pick_next_exploration_leg()
	else:
		_wander_timer -= delta; if _wander_timer <= 0.0: _pick_next_exploration_leg()

func _pick_next_exploration_leg() -> void:
	if _ensure_playmate() == null: return
	_wander_timer = randf_range(min_walk_duration, max_walk_duration)
	var pname: String = playmate.get("playmate_name") if playmate != null and playmate.get("playmate_name") != null else ""
	var arch: int = playmate.get("archetype") if playmate != null and playmate.get("archetype") != null else 0
	itinerary_planner.ensure_itinerary(self, pname, arch, home_position)
	var next_dest := itinerary_planner.get_next_destination(_get_pos(playmate))
	is_visiting_home = (assigned_house != null and next_dest.distance_to(home_position) < 35.0)
	playmate.move_to(next_dest, false)

func _process_invited_behavior(delta: float) -> void:
	if _ensure_playmate() == null: return
	_peer_check_timer -= delta
	if _peer_check_timer <= 0.0:
		_peer_check_timer = randf_range(4.0, 7.5); if randf() < 0.45 and try_invite_peer(): return
	var base := _get_active_base()
	if base != null:
		if _get_pos(playmate).distance_to(_get_pos(base)) > 65.0:
			playmate.move_to(_get_pos(base) + PlaymateKidBehavior.get_archetype_offset(playmate, Vector2.DOWN), false); return
		elif not playmate.has_target: _process_lingering_curiosity(delta, _get_pos(base)); return
	var player := NodeUtils.find_player(self); if player == null: return
	var to_p := _get_pos(player) - _get_pos(playmate); var dist := to_p.length(); _banter_timer -= delta
	if dist <= follow_stop_distance or _check_player_bump(player):
		is_paused_near_player = true; if playmate.has_target: playmate.stop_movement()
		if to_p.length_squared() > 1.0: playmate.facing_direction = Direction8.from_vector(to_p)
		_process_lingering_curiosity(delta, _get_pos(player)); return
	if dist > follow_trigger_distance:
		is_paused_near_player = false
		if _is_inspecting_prop and dist > 130.0 and _banter_timer <= 0.0:
			_shout_dialogue(PlaymateKidBehavior.get_catchup_banter(playmate.get("playmate_name"))); _banter_timer = randf_range(16.0, 26.0)
		_is_inspecting_prop = false
		playmate.move_to(_get_pos(player) + PlaymateKidBehavior.get_archetype_offset(playmate, to_p) + PlaymateKidBehavior.get_barkada_flocking(playmate, player, _get_peer_playmates()), player.velocity.length() > player.speed + 10.0 and dist > 240.0)
	elif not playmate.has_target:
		is_paused_near_player = false; _process_lingering_curiosity(delta, _get_pos(player))

func _process_lingering_curiosity(delta: float, target_pos: Vector2) -> void:
	if _curiosity_pause_timer > 0.0:
		_curiosity_pause_timer -= delta; _fidget_timer -= delta
		if _fidget_timer <= 0.0: _fidget_timer = randf_range(1.5, 3.0); playmate.facing_direction = PlaymateKidBehavior.get_random_facing(playmate.facing_direction)
		if _curiosity_pause_timer <= 0.0: _wander_timer = randf_range(3.5, 6.0)
		return
	if _is_inspecting_prop:
		var collided := playmate.get_slide_collision_count() > 0
		if not playmate.has_target or _get_pos(playmate).distance_to(playmate.target_position) <= 24.0 or collided:
			playmate.stop_movement(); _is_inspecting_prop = false; _curiosity_pause_timer = randf_range(2.0, 3.5)
			if collided and not playmate.get_slide_collision(0).get_normal().is_zero_approx():
				playmate.facing_direction = Direction8.from_vector(-playmate.get_slide_collision(0).get_normal())
			if _banter_timer <= 0.0 and randf() < 0.45:
				_shout_dialogue(PlaymateKidBehavior.get_inspection_banter(playmate.get("playmate_name") if playmate != null else "Kalaro")); _banter_timer = randf_range(16.0, 25.0)
			return
	_fidget_timer -= delta; if _fidget_timer <= 0.0: _fidget_timer = randf_range(1.8, 3.8); playmate.facing_direction = PlaymateKidBehavior.get_random_facing(playmate.facing_direction)
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(3.0, 5.5); _is_inspecting_prop = PlaymateKidBehavior.trigger_curiosity_wander(playmate, target_pos, _get_peer_playmates())
		if _banter_timer <= 0.0 and randf() < 0.35 and not _is_inspecting_prop:
			_shout_dialogue(PlaymateKidBehavior.get_ambient_banter(playmate.get("playmate_name") if playmate != null else "")); _banter_timer = randf_range(16.0, 25.0)

func _check_player_bump(player: Node2D) -> bool:
	if playmate == null or player == null: return false
	return (_get_pos(player) - _get_pos(playmate)).length() <= 24.0 or (playmate.get_slide_collision_count() > 0 and playmate.get_slide_collision(0).get_collider() == player)

func try_invite_peer() -> bool:
	if _ensure_playmate() == null: return false
	var uninvited := _find_uninvited_friends(); if uninvited.is_empty(): return false
	var my_pos := _get_pos(playmate)
	uninvited.sort_custom(func(a: Node2D, b: Node2D) -> bool: return my_pos.distance_squared_to(_get_pos(a)) < my_pos.distance_squared_to(_get_pos(b)))
	_peer_target = uninvited[0]; _is_inviting_peer = true
	var fname: String = _peer_target.get("playmate_name") if _peer_target.get("playmate_name") != null else _peer_target.name
	_shout_dialogue("Yayain ko si %s!" % [fname]); playmate.move_to(_get_pos(_peer_target) + Vector2(28.0, 0.0), false)
	return true

func cancel_peer_invitation() -> void:
	_is_inviting_peer = false
	_peer_target = null

func _process_peer_invitation() -> void:
	if _peer_target == null or _peer_target.get("is_invited"): _is_inviting_peer = false; return
	if _get_pos(playmate).distance_to(_get_pos(_peer_target)) <= 55.0:
		var inter: Area2D = _peer_target.get_node_or_null("PlaymateInteractor")
		if inter != null and inter.has_method("interact"): inter.interact(playmate)
		_is_inviting_peer = false; _wander_timer = 2.0
func _shout_dialogue(text: String) -> void:
	var inter: Area2D = playmate.get_node_or_null("PlaymateInteractor") if playmate != null else null
	if inter != null and inter.has_method("show_dialogue"): inter.show_dialogue(text, 2.5)
