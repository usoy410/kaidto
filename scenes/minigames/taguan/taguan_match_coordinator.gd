class_name TaguanMatchCoordinator
extends Node2D

## Master Coordinator for Taguan (Hide & Seek) in Project Kaidto.
##
## Coordinates match flow and delegates to focused sub-components:
## - TaguanChantDirector: 15-second rhythmic chant countdown and base boundary enforcement.
## - TaguanRosterManager: Active hiders, caught/saved participants, and sideline positions.
## - TaguanSeekerAI: Autonomous vision sweeps, stealth spotting, and hider sneak mechanics.
## - MaibaTayaLogic / MaibaTayaCircleScene: Filipino palm-reveal Seeker selection ritual.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")
const TaguanHUDScript = preload("res://scenes/minigames/taguan/taguan_hud.gd")
const MaibaTayaLogicScript = preload("res://scenes/minigames/taguan/maiba_taya_logic.gd")
const MaibaTayaHUDScript = preload("res://scenes/minigames/taguan/maiba_taya_hud.gd")

const TaguanChantDirector = preload("res://scenes/minigames/taguan/components/taguan_chant_director.gd")
const TaguanRosterManager = preload("res://scenes/minigames/taguan/components/taguan_roster_manager.gd")
const TaguanSeekerAI = preload("res://scenes/minigames/taguan/components/taguan_seeker_ai.gd")
const TaguanHidingPlanner = preload("res://scenes/minigames/taguan/components/taguan_hiding_planner.gd")
const MIN_PLAYERS := 3

signal maiba_taya_started(candidates: Array[Node2D])
signal seeker_chosen(seeker: Node2D)
signal match_started(base_spot: Area2D, taya: Node2D)
signal count_tick(remaining_seconds: int, chant_line: String)
signal seeker_cheat_warning(seeker: Node2D)
signal seeking_started()
signal hider_spotted(seeker: Node2D, hider: Node2D)
signal hider_saved(hider: Node2D, is_save_all: bool)
signal hider_caught(hider: Node2D)
signal match_cancelled
signal match_concluded(saved_count: int, caught_count: int)
signal series_concluded(results: Array[Dictionary])

enum MatchPhase {
	IDLE,
	MAIBA_TAYA,
	COUNTING,
	SEEKING,
	ROUND_OVER,
	SETUP,
}

## Sub-controllers
var chant_director: TaguanChantDirector = TaguanChantDirector.new()
var roster: TaguanRosterManager = TaguanRosterManager.new()
var seeker_ai: TaguanSeekerAI = TaguanSeekerAI.new()
var hiding_planner: TaguanHidingPlanner = TaguanHidingPlanner.new()
var hider_visibility := TaguanHiderVisibility.new()
var identification := TaguanIdentification.new()

@export_group("Match Settings")
@export var counting_duration: int:
	get: return chant_director.counting_duration
	set(value): chant_director.counting_duration = value

var _menu_player: Node2D
var _player_physics_enabled := true
var _player_input_enabled := true
var series := TaguanSeries.new()
var _setup_participants: Array[Node2D] = []
@onready var series_panel: TaguanSeriesPanel = get_node_or_null("CanvasLayer/SeriesPanel")

var phase: MatchPhase = MatchPhase.IDLE
var active_base: Area2D = null

var taya: Node2D:
	get: return roster.taya
	set(value): roster.taya = value

var hiders: Array[Node2D]:
	get: return roster.hiders
	set(value): roster.hiders = value

var saved_hiders: Array[Node2D]:
	get: return roster.saved_hiders
	set(value): roster.saved_hiders = value

var caught_hiders: Array[Node2D]:
	get: return roster.caught_hiders
	set(value): roster.caught_hiders = value

var invited_playmates: Array[Node2D]:
	get: return roster.invited_playmates
	set(value): roster.invited_playmates = value

var spotted_hiders: Array[Node2D]:
	get: return roster.spotted_hiders
	set(value): roster.spotted_hiders = value

var current_chase_target: Node2D:
	get: return roster.current_chase_target
	set(value): roster.current_chase_target = value

var cheat_warning_count: int:
	get: return chant_director.cheat_warning_count
	set(value): chant_director.cheat_warning_count = value

var _countdown_seconds: int:
	get: return chant_director.countdown_seconds
	set(value): chant_director.countdown_seconds = value

var maiba_candidates: Array[Node2D] = []
var maiba_all_participants: Array[Node2D] = []
var maiba_round: int = 1
var _maiba_pending_participants: Array[Node2D] = []
var _selection_version: int = 0

@onready var hud: Control = get_node_or_null("CanvasLayer/TaguanHUD") if has_node("CanvasLayer/TaguanHUD") else get_node_or_null("TaguanHUD")
@onready var maiba_hud: Control = get_node_or_null("CanvasLayer/MaibaTayaCircleScene") if has_node("CanvasLayer/MaibaTayaCircleScene") else (get_node_or_null("CanvasLayer/MaibaTayaHUD") if has_node("CanvasLayer/MaibaTayaHUD") else get_node_or_null("MaibaTayaHUD"))
var _day_night_cycle: DayNightCycle = null


func _init() -> void:
	chant_director.count_tick.connect(func(sec: int, v: String) -> void: count_tick.emit(sec, v))
	chant_director.seeker_cheat_warning.connect(func(s: Node2D) -> void: seeker_cheat_warning.emit(s))
	roster.hider_saved.connect(func(h: Node2D, s: bool) -> void: hider_saved.emit(h, s))
	roster.hider_caught.connect(func(h: Node2D) -> void:
		series.record_catch(h)
		hider_caught.emit(h))


func _ready() -> void:
	identification.coordinator = self
	add_to_group("taguan_coordinators")
	_ensure_hud()
	var dnc := _get_day_night_cycle()
	if dnc != null and not dnc.night_started.is_connected(_on_night_started):
		dnc.night_started.connect(_on_night_started)

	if series_panel != null and not series_panel.start_requested.is_connected(confirm_series_setup):
		series_panel.start_requested.connect(confirm_series_setup)
		series_panel.next_requested.connect(advance_round)
		series_panel.replay_requested.connect(replay_series)
		series_panel.leave_requested.connect(cancel_match)
	_connect_base_spots()
	_connect_playmates()


func _physics_process(delta: float) -> void:
	identification.cooldown = maxf(0.0, identification.cooldown - delta)
	match phase:
		MatchPhase.COUNTING:
			_process_counting_cadence(delta)
			_process_counting_boundary(delta)
		MatchPhase.SEEKING:
			_process_seeking_phase(delta)
	_update_hider_visibility()


## Restrict the player-Taya view only during counting and seeking.
func _update_hider_visibility() -> void:
	var player := _find_player()
	var restricted := player != null and taya == player and phase in [MatchPhase.COUNTING, MatchPhase.SEEKING]
	hider_visibility.update(player, hiders, restricted, phase == MatchPhase.COUNTING, identification.identified)


func _exit_tree() -> void:
	_lock_counting_flashlight(false)
	_set_menu_lock(false)
	hider_visibility.restore_all()


func start_match(base: Area2D, chosen_taya: Node2D, participants: Array[Node2D]) -> void:
	if base == null or chosen_taya == null or participants.is_empty():
		return

	identification.reset(self)
	_lock_counting_flashlight(false)
	_selection_version += 1
	_set_menu_lock(false)
	active_base = base
	if "is_game_active" in active_base:
		active_base.is_game_active = true
	if "is_active_base" in active_base:
		active_base.is_active_base = true
	_connect_base_spot(active_base)

	if series.round_number == 0:
		series.begin(participants)
	if series_panel != null: series_panel.hide()
	roster.setup(chosen_taya, participants)

	phase = MatchPhase.COUNTING
	chant_director.reset(counting_duration)
	hiding_planner.reset()

	if taya is PlaymateScript:
		taya.taguan_state = PlaymateScript.TaguanState.HIDING
		taya.global_position = active_base.global_position + Vector2(0, 28)
		taya.facing_direction = Direction8.FacingDirection.NORTH
		taya.stop_movement()
	elif taya != null:
		taya.global_position = active_base.global_position + Vector2(0, 28)
		if "facing_direction" in taya:
			taya.facing_direction = Direction8.FacingDirection.NORTH

	_scatter_npc_hiders()

	# If the player is the Seeker, simulate closing eyes (pitch black screen, only player light)
	if taya == _find_player():
		var dnc := _get_day_night_cycle()
		if dnc != null:
			dnc.ambient_color_override = Color(0.0, 0.0, 0.0, 1.0)
		_lock_counting_flashlight(true)
		if taya.has_method("set_flashlight_on"):
			taya.set_flashlight_on(false)
		if hud != null and hud.has_method("set_closed_eyes_mode"):
			hud.set_closed_eyes_mode(true)

	_set_vignette_active(false, 0.0)
	_set_gameplay_ui_visible(true)

	if hud != null:
		hud.set_hud_visible(true)
		hud.update_timer(_countdown_seconds)
		hud.update_chant("Tagu-taguan, maliwanag ang buwan!")
		_update_hud_status()

	_update_hider_visibility()
	match_started.emit(active_base, taya)


func _process_counting_cadence(delta: float) -> void:
	if active_base != null:
		hiding_planner.process_hiders_arrival(hiders, active_base.global_position)

	var count_res := chant_director.process_counting(delta)
	if count_res.ticked:
		if hud != null:
			hud.update_timer(count_res.remaining)
			hud.update_chant(count_res.chant_line)
		if count_res.ended:
			_begin_seeking_phase()


func _process_counting_boundary(delta: float) -> void:
	if active_base != null and taya != null:
		var radius: float = float(active_base.get("chalk_radius")) if "chalk_radius" in active_base else 56.0
		var cheated := chant_director.enforce_boundary(taya, active_base.global_position, radius, delta, taya == _find_player())
		if cheated:
			_notify_hud("Bawal Dumaya!", "Bumalik sa bilog ng Base habang nagbibilang!")


func _begin_seeking_phase() -> void:
	_lock_counting_flashlight(false)
	phase = MatchPhase.SEEKING
	seeker_ai.reset()

	# Re-open eyes (restore normal night ambient lighting)
	var dnc := _get_day_night_cycle()
	if dnc != null:
		dnc.ambient_color_override = Color(0.0, 0.0, 0.0, 0.0)

	if taya is PlaymateScript:
		taya.taguan_state = PlaymateScript.TaguanState.TAYA
		if taya.vision_cone != null and not taya.vision_cone.target_spotted.is_connected(_on_taya_spotted_target):
			taya.vision_cone.target_spotted.connect(_on_taya_spotted_target)

	if hud != null:
		if hud.has_method("set_closed_eyes_mode"):
			hud.set_closed_eyes_mode(false)
		hud.update_timer(0)
		hud.update_chant("HANAP NA!")

	# If player is the seeker, open the vignette overlay around them
	if taya == _find_player():
		_set_vignette_active(true, 1.0)
	else:
		_set_vignette_active(false, 0.0)

	_update_hider_visibility()
	seeking_started.emit()


func _process_seeking_phase(delta: float) -> void:
	if taya == null or active_base == null:
		return

	var base_pos: Vector2 = active_base.global_position
	var chalk_rad: float = float(active_base.get("chalk_radius")) if "chalk_radius" in active_base else 56.0

	# 1. Direct physical proximity tag (touching distance <= 40px)
	for h in hiders:
		if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
			continue
		if taya.global_position.distance_to(h.global_position) <= 40.0:
			tag_hider_directly(h)
			if caught_hiders.has(h): break

	if phase != MatchPhase.SEEKING: return

	# 2. Arrival at Base during active race
	# Check if any spotted hider reached the base before the seeker
	var resolved_hider: Node2D = null
	for spotted in spotted_hiders:
		if spotted != null and not caught_hiders.has(spotted) and not saved_hiders.has(spotted):
			if spotted.global_position.distance_to(base_pos) <= chalk_rad + 8.0:
				resolved_hider = spotted
				break

	if resolved_hider != null:
		_on_base_tagged(resolved_hider)
	elif not spotted_hiders.is_empty() and taya.global_position.distance_to(base_pos) <= chalk_rad + 8.0:
		# Seeker reached the base first! Catch all currently remembered/spotted hiders
		_on_base_tagged(taya)

	if phase != MatchPhase.SEEKING: return

	# 3. Sneaking un-spotted hiders reaching Base
	for h in hiders:
		if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
			continue
		if not spotted_hiders.has(h) and h.global_position.distance_to(base_pos) <= chalk_rad + 4.0:
			_on_base_tagged(h)

	if phase != MatchPhase.SEEKING: return
	var bushes: Array = get_tree().get_nodes_in_group("bushes") if is_inside_tree() else []

	# 4. Line-of-sight and sound checks (spotting hiders)
	var spotted_new := seeker_ai.check_sight_and_sound_all(taya, hiders, saved_hiders, caught_hiders)
	for s in spotted_new:
		if not spotted_hiders.has(s):
			_on_taya_spotted_target(s)

	# 5. Danger detection for hidden NPCs near Seeker
	if spotted_hiders.is_empty():
		var panicked := hiding_planner.process_hider_danger(hiders, saved_hiders, caught_hiders, taya.global_position, base_pos, current_chase_target)
		if panicked != null:
			_on_taya_spotted_target(panicked)
			return

	# 6. Seeker autonomous patrol and scanning
	if spotted_hiders.is_empty():
		seeker_ai.process_patrol_and_scan(taya, base_pos, bushes, delta)

	# 7. Sneak-to-Base for NPC hiders
	seeker_ai.process_hider_sneaking(hiders, saved_hiders, caught_hiders, current_chase_target, taya.global_position, base_pos, delta)


## Every spotting route, including hider panic, must pass the seeker's sight policy.
func _seeker_can_see(target: Node2D) -> bool:
	if not is_instance_valid(taya) or not is_instance_valid(target): return false
	if taya is PlaymateScript:
		return taya.vision_cone != null and taya.vision_cone.can_see_target(target)
	return PlayerSeekerSight.can_see(taya, target)


func _on_taya_spotted_target(target: Node2D) -> void:
	if taya == _find_player() and not identification.identified.has(target): return
	if phase != MatchPhase.SEEKING or target == taya or spotted_hiders.has(target):
		return
	if not _seeker_can_see(target):
		return

	if hiders.has(target) and not saved_hiders.has(target) and not caught_hiders.has(target):
		if not spotted_hiders.has(target):
			spotted_hiders.append(target)
		seeker_ai.seeker_is_scanning = false
		hider_spotted.emit(taya, target)

		var tname: String = MaibaTayaLogicScript._get_name(target)
		if hud != null:
			if spotted_hiders.size() > 1:
				hud.update_chant("NAKITA KAYO! Takbuhan sa base!")
			else:
				hud.update_chant("NAKITA SI %s! Takbo sa base!" % [tname])

		if taya is PlaymateScript:
			var runner_vel: Vector2 = target.velocity if ("velocity" in target and target.velocity is Vector2) else Vector2.ZERO
			var base_pos: Vector2 = active_base.global_position if active_base != null else Vector2.ZERO
			var intercept := seeker_ai.calculate_lead_interception_point(taya.global_position, target.global_position, runner_vel, base_pos)
			taya.move_to(intercept, true)
		if target is PlaymateScript:
			target.move_to(active_base.global_position + Vector2(0, 28), true)
		elif target == _find_player():
			_notify_hud("Nakita ka ng Taya!", "Takbo sa Base bago ka maunahan!")


## Directly tags and catches a hider via physical touch or [E] interaction.
func tag_hider_directly(hider: Node2D) -> void:
	if taya == _find_player() and not identification.identified.has(hider): return
	if phase != MatchPhase.SEEKING or hider == null:
		return
	if not hiders.has(hider) or saved_hiders.has(hider) or caught_hiders.has(hider):
		return
	if not StealthRules.clear_contact(taya, hider):
		return

	var base_pos: Vector2 = active_base.global_position if active_base != null else Vector2.ZERO
	spotted_hiders.erase(hider)

	roster.catch_hider(hider, base_pos)
	var hname: String = MaibaTayaLogicScript._get_name(hider)
	if hud != null:
		hud.update_chant(("BONG %s! SUSUNOD NA TAYA!" if series.first_caught == hider else "BONG %s!") % [hname])
		_update_hud_status()
	_notify_hud("Huli si %s!" % [hname], "Nahuli sa Taguan!")
	_check_round_end_condition()


func _on_base_tagged(actor: Node2D) -> void:
	if phase == MatchPhase.IDLE:
		_trigger_game_start_from_base(actor)
		return
	elif phase == MatchPhase.MAIBA_TAYA:
		_prompt_maiba_taya_round()
		return

	if phase != MatchPhase.SEEKING:
		return

	var base_pos: Vector2 = active_base.global_position if active_base != null else Vector2.ZERO

	if actor == taya:
		# Seeker touches base first: all currently spotted hiders are caught!
		if not spotted_hiders.is_empty():
			var to_catch := spotted_hiders.duplicate()
			var names: Array[String] = []
			for target_caught in to_catch:
				if not caught_hiders.has(target_caught) and not saved_hiders.has(target_caught):
					var tname: String = MaibaTayaLogicScript._get_name(target_caught)
					names.append(tname)
					roster.catch_hider(target_caught, base_pos)
			if hud != null and not names.is_empty():
				hud.update_chant("BONG %s!" % [", ".join(names)])
				_update_hud_status()
			_check_round_end_condition()
	elif hiders.has(actor) and not saved_hiders.has(actor):
		var save_res := roster.save_hider(actor, base_pos)
		spotted_hiders.erase(actor)
		if hud != null:
			var aname: String = MaibaTayaLogicScript._get_name(actor)
			var banner := "SAVE ALL!" if save_res.is_save_all else "SAVE: %s!" % [aname]
			hud.update_chant(banner)
			_update_hud_status()
		_check_round_end_condition()


func _check_round_end_condition() -> void:
	if roster.is_all_resolved():
		_conclude_round()


func _conclude_round() -> void:
	_lock_counting_flashlight(false)
	if phase == MatchPhase.ROUND_OVER: return
	hider_visibility.restore_all()
	phase = MatchPhase.ROUND_OVER
	if active_base != null and "is_game_active" in active_base:
		active_base.is_game_active = false

	var dnc := _get_day_night_cycle()
	if dnc != null:
		dnc.ambient_color_override = Color(0.0, 0.0, 0.0, 0.0)

	_set_vignette_active(false, 0.5)

	for actor in series.participants:
		if actor is PlaymateScript:
			actor.stop_movement()
			actor.taguan_state = PlaymateScript.TaguanState.SAVED
	series.finish(taya, saved_hiders.size(), caught_hiders.size())
	var result_text := "TAPOS ANG ROUND!"
	if hud != null:
		if hud.has_method("set_closed_eyes_mode"):
			hud.set_closed_eyes_mode(false)
		hud.show_round_result(result_text)

	_set_menu_lock(true)
	if series_panel != null: series_panel.show_results(series)
	match_concluded.emit(saved_hiders.size(), caught_hiders.size())
	if series.is_complete(): series_concluded.emit(series.results.duplicate(true))


## Cancels an outing without presenting an unfinished match as a win or loss.
func cancel_match() -> void:
	_lock_counting_flashlight(false)
	identification.reset(self)
	match_cancelled.emit()
	_set_menu_lock(false)
	hider_visibility.restore_all()
	_selection_version += 1
	series.clear()
	_setup_participants.clear()
	if series_panel != null: series_panel.hide()
	phase = MatchPhase.IDLE
	for spot in get_tree().get_nodes_in_group("taguan_base_spots"):
		spot.is_game_active = false
		spot.is_active_base = false
		spot.queue_redraw()
	var party := get_parent().get_node_or_null("PartyCompanions") as PartyCompanions
	if party != null: party.disband()
	else: clear_playmate_invitations()
	for friend in get_tree().get_nodes_in_group("playmates"):
		friend.taguan_state = PlaymateScript.TaguanState.IDLE
		friend.clear_invitation()
	roster.setup(null, [])
	maiba_candidates.clear()
	maiba_all_participants.clear()
	_maiba_pending_participants.clear()
	active_base = null
	if hud != null:
		hud.set_closed_eyes_mode(false)
		hud.set_hud_visible(false)
		hud.visible = false
	if maiba_hud != null:
		maiba_hud.hide_hud()
		maiba_hud.visible = false
	_set_gameplay_ui_visible(true)
	_set_vignette_active(false, 0.0)
	var cycle := _get_day_night_cycle()
	if cycle != null:
		cycle.ambient_color_override = Color(0, 0, 0, 0)

func clear_playmate_invitations() -> void:
	for member in invited_playmates:
		if is_instance_valid(member) and member is PlaymateScript:
			member.clear_invitation()
	invited_playmates.clear()


func _update_hud_status() -> void:
	if hud != null:
		var remaining := roster.get_remaining_count()
		hud.update_round(series.round_number, series.round_limit)
		hud.update_status("Nakatago: %d\nLigtas: %d\nTaya: %s" % [remaining, saved_hiders.size(), MaibaTayaLogic._get_name(taya)])


func get_sideline_position(is_caught: bool, slot_index: int) -> Vector2:
	var base_pos: Vector2 = active_base.global_position if active_base != null else Vector2.ZERO
	return roster.get_sideline_position(base_pos, is_caught, slot_index)


## Maiba Taya flow
func start_maiba_taya_selection(base: Area2D, participants: Array[Node2D]) -> void:
	if base == null or participants.is_empty():
		return

	_selection_version += 1
	active_base = base
	_connect_base_spot(active_base)
	_ensure_hud()

	_set_menu_lock(true)
	phase = MatchPhase.MAIBA_TAYA
	maiba_all_participants = participants.duplicate()
	maiba_candidates = participants.duplicate()
	maiba_round = 1
	_maiba_pending_participants = participants.duplicate()

	maiba_taya_started.emit(maiba_candidates)
	_position_participants_around_base(participants)
	_set_gameplay_ui_visible(false)
	_prompt_maiba_taya_round()


func _position_participants_around_base(participants: Array[Node2D]) -> void:
	if active_base == null: return
	var base_pos: Vector2 = active_base.global_position
	var count := participants.size()
	for i in range(count):
		var p := participants[i]
		if p is PlaymateScript:
			var angle := (float(i) / float(count)) * TAU
			var slot_pos := base_pos + Vector2(cos(angle), sin(angle)) * 48.0
			p.move_to(slot_pos, false)
			p.facing_direction = Direction8.from_vector(base_pos - slot_pos)
		elif p != null and p == _find_player():
			var angle := (float(i) / float(count)) * TAU
			var slot_pos := base_pos + Vector2(cos(angle), sin(angle)) * 48.0
			p.global_position = slot_pos
			if "velocity" in p:
				p.velocity = Vector2.ZERO
			if "facing_direction" in p:
				p.facing_direction = Direction8.from_vector(base_pos - slot_pos)


func _prompt_maiba_taya_round() -> void:
	if phase != MatchPhase.MAIBA_TAYA:
		return
	var version := _selection_version
	_ensure_hud()
	var player_node := _find_player()
	var is_player_candidate: bool = maiba_candidates.has(player_node)

	if maiba_hud != null:
		if not maiba_hud.player_choice_selected.is_connected(_on_maiba_player_choice):
			maiba_hud.player_choice_selected.connect(_on_maiba_player_choice)
		maiba_hud.setup_participants(maiba_candidates, maiba_all_participants)
		maiba_hud.show_selection_prompt(is_player_candidate, maiba_round)

	if not is_player_candidate:
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(1.2).timeout.connect(func() -> void:
				if version == _selection_version: _resolve_maiba_round_with_choices(0)
			)
		else:
			call_deferred("_resolve_maiba_round_with_choices", 0)


func _on_maiba_player_choice(choice: int) -> void:
	_resolve_maiba_round_with_choices(choice)


func _resolve_maiba_round_with_choices(player_choice: int) -> void:
	if phase != MatchPhase.MAIBA_TAYA:
		return
	var version := _selection_version
	var player_node := _find_player()
	var choices: Dictionary = {}

	for c in maiba_candidates:
		if c == player_node:
			choices[c] = player_choice
		else:
			choices[c] = MaibaTayaLogicScript.PALM_UP if (randf() < 0.5) else MaibaTayaLogicScript.PALM_DOWN

	var round_result := MaibaTayaLogicScript.resolve_round(maiba_candidates, choices)
	if maiba_hud != null:
		maiba_hud.display_round_result(round_result, maiba_all_participants)

	_shout_maiba_reaction(round_result)

	if round_result.seeker != null:
		var seeker: Node2D = round_result.seeker
		taya = seeker
		seeker_chosen.emit(seeker)
		var sname := MaibaTayaLogicScript._get_name(seeker)
		_notify_hud("Nahanap ang Taya!", "Si %s ang Taya sa Taguan!" % [sname])

		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(2.2).timeout.connect(func() -> void:
				if version != _selection_version: return
				if maiba_hud != null: maiba_hud.hide_hud()
				start_match(active_base, seeker, _maiba_pending_participants)
			)
		else:
			if maiba_hud != null: maiba_hud.hide_hud()
			start_match(active_base, seeker, _maiba_pending_participants)
	else:
		maiba_candidates = round_result.remaining.duplicate()
		maiba_round += 1
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(1.8).timeout.connect(func() -> void:
				if version == _selection_version: _prompt_maiba_taya_round()
			)
		else:
			call_deferred("_prompt_maiba_taya_round")


func _shout_maiba_reaction(round_result: Dictionary) -> void:
	if maiba_candidates.is_empty(): return
	var speaker: Node2D = null
	for c in maiba_candidates:
		if c != _find_player() and c is PlaymateScript:
			speaker = c
			break
	if speaker == null: return
	var inter: Area2D = speaker.get_node_or_null("PlaymateInteractor")
	if inter == null or not inter.has_method("show_dialogue"): return

	if round_result.seeker != null:
		if round_result.seeker == speaker:
			inter.show_dialogue("Hala, ako ang taya! Bibilang na 'ko!", 3.0)
		else:
			inter.show_dialogue("Taya ka, %s! Magtago na tayo!" % [MaibaTayaLogicScript._get_name(round_result.seeker)], 3.0)
	elif round_result.is_tie:
		inter.show_dialogue("Aba, pareho! Ulit, ulit!", 2.0)
	else:
		inter.show_dialogue("Ligtas ako! Laban pa kayo!", 2.0)


## Open-world connectivity & helper methods
func _connect_base_spots() -> void:
	var spots: Array[Node] = []
	if is_inside_tree() and get_tree() != null:
		spots.append_array(get_tree().get_nodes_in_group("taguan_base_spots"))
	if get_parent() != null:
		var props := get_parent().get_node_or_null("Props")
		if props != null:
			for child in props.get_children():
				if child is BaseSpotScript and not spots.has(child): spots.append(child)
		for sibling in get_parent().get_children():
			if sibling is BaseSpotScript and not spots.has(sibling): spots.append(sibling)
	for spot in spots:
		if spot is BaseSpotScript: _connect_base_spot(spot)


func _connect_base_spot(spot: Area2D) -> void:
	if spot == null:
		return
	if spot.has_signal("base_selected") and not spot.base_selected.is_connected(_on_base_selected):
		spot.base_selected.connect(_on_base_selected)
	if spot.has_signal("base_tagged") and not spot.base_tagged.is_connected(_on_base_tagged):
		spot.base_tagged.connect(_on_base_tagged)


func _on_base_selected(spot: Area2D) -> void:
	active_base = spot
	_connect_playmates()
	for pm in invited_playmates:
		if pm != null and pm.has_method("move_to"):
			var offset := Vector2(randf_range(-25.0, 25.0), randf_range(20.0, 35.0))
			pm.move_to(active_base.global_position + offset, false)


func _connect_playmates() -> void:
	var nodes: Array[Node] = []
	if is_inside_tree() and get_tree() != null:
		nodes.append_array(get_tree().get_nodes_in_group("playmates"))
	if get_parent() != null:
		var pm_container := get_parent().get_node_or_null("Playmates")
		if pm_container != null:
			for child in pm_container.get_children():
				if not nodes.has(child): nodes.append(child)
		for sibling in get_parent().get_children():
			if (sibling is PlaymateScript or sibling.has_node("PlaymateInteractor")) and not nodes.has(sibling):
				nodes.append(sibling)
	for node in nodes:
		var interactor: Area2D = node.get_node_or_null("PlaymateInteractor")
		if interactor != null and not interactor.playmate_invited.is_connected(_on_playmate_invited):
			interactor.playmate_invited.connect(_on_playmate_invited)


func _on_playmate_invited(playmate: Node2D) -> void:
	if not invited_playmates.has(playmate): invited_playmates.append(playmate)
	var party := get_parent().get_node_or_null("PartyCompanions") as PartyCompanions
	if party != null: party.invite(playmate)
	if active_base != null and playmate.has_method("move_to"):
		var offset := Vector2(randf_range(-25.0, 25.0), randf_range(20.0, 35.0))
		playmate.move_to(active_base.global_position + offset, false)
	var pname: String = playmate.get("playmate_name") if playmate.get("playmate_name") != null else playmate.name
	if invited_playmates.size() >= 3:
		_notify_hud("Kumpleto na ang kalaro!", "Pumunta sa Base Tree para magsimula!")
	else:
		_notify_hud("Niyaya si %s!" % [pname], "Kalaro: %d/3" % [invited_playmates.size()])


func _scatter_npc_hiders() -> void:
	if active_base == null:
		return
	hiding_planner.plan_hiding_spots(hiders, active_base.global_position, get_tree() if is_inside_tree() else null)


func invited_party_playmates() -> Array[Node2D]:
	var players: Array[Node2D] = []
	var party := get_parent().get_node_or_null("PartyCompanions") as PartyCompanions
	if party != null:
		for member in party.members():
			if member is PlaymateScript: players.append(member)
	for member in invited_playmates:
		if is_instance_valid(member) and not players.has(member): players.append(member)
	return players


func start_from_party(player: Player) -> bool:
	if phase != MatchPhase.IDLE or not is_night_time() or invited_party_playmates().size() + 1 < MIN_PLAYERS:
		return false
	if not is_instance_valid(active_base):
		var distance := INF
		for tree in get_tree().get_nodes_in_group("taguan_base_spots"):
			if not get_parent().is_ancestor_of(tree): continue
			var gap := player.global_position.distance_squared_to((tree as Node2D).global_position)
			if gap < distance:
				distance = gap
				active_base = tree
		if active_base == null: return false
		active_base.set_as_active_base()
		_connect_base_spot(active_base)
	_trigger_game_start_from_base(player)
	return phase == MatchPhase.SETUP


## Initiates the Taguan match and Maiba Taya ritual from the active base tree.
##
## Validates nocturnal conditions and participant requirements. Taguan with Maiba Taya
## mathematically requires at least 3 total participants (Player + at least 2 playmates)
## to resolve palm up/down minority outcomes without permanent ties.
func _trigger_game_start_from_base(trigger_actor: Node2D = null) -> void:
	if active_base == null:
		return
	if not is_night_time():
		_notify_hud("Sa gabi pa ang Taguan!", "Hintaying sumapit ang 6:00 PM bago magsimula.")
		return
	_connect_playmates()

	var player_node: Node2D = _find_player()
	if player_node == null and trigger_actor != null:
		player_node = trigger_actor

	var valid_invited := invited_party_playmates()

	if valid_invited.is_empty():
		_notify_hud("Walang kalaro!", "Mag-aya muna ng mga kalaro bago magsimula ng Taguan!")
		return

	# Traditional barrio Taguan with Maiba Taya requires at least 3 participants (Player + at least 2 playmates)
	# so minority-palm selection can resolve without permanent ties.
	if valid_invited.size() + 1 < MIN_PLAYERS:
		_notify_hud("Kulang pa sa kalaro!", "Kailangan ng kahit 2 kalaro para makapag-Taguan! (Kalaro: %d/2)" % [valid_invited.size()])
		return

	var participants: Array[Node2D] = []
	participants.append_array(valid_invited)
	for member in valid_invited:
		if member is PlaymateScript: member.is_invited = true
	if player_node != null and not participants.has(player_node):
		participants.append(player_node)

	_setup_participants = participants.duplicate()
	_set_menu_lock(true)
	phase = MatchPhase.SETUP
	if series_panel != null: series_panel.show_setup()


## UI arrows must navigate the menu without moving the player in the world.
func _set_menu_lock(locked: bool) -> void:
	_set_gameplay_ui_visible(not locked)
	if locked:
		if is_instance_valid(_menu_player): return
		_menu_player = _find_player()
		if _menu_player == null: return
		_player_physics_enabled = _menu_player.is_physics_processing()
		_player_input_enabled = _menu_player.is_processing_unhandled_input()
		_menu_player.set_physics_process(false)
		_menu_player.set_process_unhandled_input(false)
		if "velocity" in _menu_player: _menu_player.velocity = Vector2.ZERO
	elif is_instance_valid(_menu_player):
		_menu_player.set_physics_process(_player_physics_enabled)
		_menu_player.set_process_unhandled_input(_player_input_enabled)
		_menu_player = null

## Regroup on walkable ground in front of the trunk before assigning fresh roles.
func _reset_round_positions() -> void:
	var space := get_world_2d().direct_space_state
	var used: Array[Vector2] = []
	for actor in series.participants:
		if not is_instance_valid(actor): continue
		if actor is PlaymateScript: actor.stop_movement()
		for distance in [60, 100, 140, 180]:
			var placed := false
			for x in [0, -40, 40, -80, 80, -120, 120]:
				var point := active_base.global_position + Vector2(x, distance)
				if not used.has(point) and PlaymatePathPlanner.is_walkable(point, space):
					actor.global_position = point
					if "velocity" in actor: actor.velocity = Vector2.ZERO
					used.append(point)
					placed = true
					break
			if placed: break


## Setup waits for an explicit length choice before the first Maiba Taya throw.
func confirm_series_setup(rounds: int = 3) -> void:
	if phase != MatchPhase.SETUP or active_base == null: return
	series.begin(_setup_participants, rounds)
	if series_panel != null: series_panel.hide()
	start_maiba_taya_selection(active_base, series.participants)

## Subsequent rounds reuse the first actual catch, never a mere sighting.
func advance_round() -> void:
	if phase != MatchPhase.ROUND_OVER or series.is_complete(): return
	if not is_instance_valid(active_base) or not is_instance_valid(series.next_seeker):
		cancel_match()
		return
	var seeker := series.next_seeker
	series.advance()
	_reset_round_positions()
	start_match(active_base, seeker, series.participants)

## A fresh match returns to the length chooser and runs Maiba Taya again.
func replay_series() -> void:
	if phase != MatchPhase.ROUND_OVER or not series.is_complete(): return
	_setup_participants = series.participants.duplicate()
	series.clear()
	_set_menu_lock(true)
	phase = MatchPhase.SETUP
	if series_panel != null: series_panel.show_setup()


func _ensure_hud() -> void:
	if hud == null and has_node("CanvasLayer/TaguanHUD"): hud = get_node_or_null("CanvasLayer/TaguanHUD")
	if hud == null: hud = get_node_or_null("TaguanHUD")
	if maiba_hud == null and has_node("CanvasLayer/MaibaTayaCircleScene"): maiba_hud = get_node_or_null("CanvasLayer/MaibaTayaCircleScene")
	if maiba_hud == null and has_node("CanvasLayer/MaibaTayaHUD"): maiba_hud = get_node_or_null("CanvasLayer/MaibaTayaHUD")
	if maiba_hud == null: maiba_hud = get_node_or_null("MaibaTayaCircleScene")
	if maiba_hud == null: maiba_hud = get_node_or_null("MaibaTayaHUD")


func _get_day_night_cycle() -> DayNightCycle:
	if _day_night_cycle == null: _day_night_cycle = NodeUtils.find_day_night_cycle(self)
	return _day_night_cycle


func is_night_time() -> bool:
	var dnc := _get_day_night_cycle()
	return true if dnc == null else dnc.is_night()


func _on_night_started() -> void:
	if phase == MatchPhase.IDLE and active_base == null:
		_notify_hud("Maliwanag ang Buwan!", "Puwede nang mag-Taguan! Pumili ng Base Tree sa malalaking puno.")


func _find_player() -> Node2D:
	for p in maiba_all_participants:
		if p != null and (p.name == "Player" or p.is_in_group("player")): return p
	if is_inside_tree():
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node2D: return players[0]
	if get_parent() != null: return get_parent().get_node_or_null("Player")
	return null


func _notify_hud(title: String, subtitle: String = "") -> void:
	var hud_nodes: Array[Node] = []
	if is_inside_tree() and get_tree() != null: hud_nodes.append_array(get_tree().get_nodes_in_group("hud"))
	elif get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling.is_in_group("hud") or sibling.has_method("show_notification"): hud_nodes.append(sibling)
	for h in hud_nodes:
		if h.has_method("show_notification"):
			h.show_notification(title, subtitle)
			return


func _get_chant_verse(seconds: int) -> String:
	return chant_director.get_chant_verse(seconds)


func _find_intelligent_patrol_point() -> Vector2:
	var bushes: Array = get_tree().get_nodes_in_group("bushes") if is_inside_tree() else []
	return seeker_ai.find_intelligent_patrol_point(active_base.global_position if active_base != null else Vector2.ZERO, bushes)


func _find_random_patrol_point() -> Vector2:
	return _find_intelligent_patrol_point()


## Controls the player-focused vignette overlay visibility during Tagu-taguan.
## Only enabled when the player is actively seeking to simulate focused, narrow search vision.
func _set_vignette_active(active: bool, duration: float = 1.0) -> void:
	var hud_nodes: Array[Node] = []
	if is_inside_tree() and get_tree() != null:
		hud_nodes.append_array(get_tree().get_nodes_in_group("hud"))
	elif get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling.is_in_group("hud"):
				hud_nodes.append(sibling)

	for h in hud_nodes:
		if h is DayNightHUD and h.vignette_overlay != null:
			h.vignette_overlay.set_active(active, duration)
			return
		elif h.has_node("%VignetteOverlay"):
			var vo := h.get_node("%VignetteOverlay")
			if vo.has_method("set_active"):
				vo.set_active(active, duration)
				return


## Toggles external gameplay HUD elements (analog clock, fast forward, virtual joystick, action buttons)
## so the screen remains uncluttered, preventing accidental inputs and focusing only on the Maiba Taya ritual.
func _set_gameplay_ui_visible(is_shown: bool) -> void:
	var hud_nodes: Array[Node] = []
	if is_inside_tree() and get_tree() != null:
		hud_nodes.append_array(get_tree().get_nodes_in_group("hud"))
	elif get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling.is_in_group("hud"):
				hud_nodes.append(sibling)

	for h in hud_nodes:
		if h is CanvasLayer or h is Control:
			h.visible = is_shown


func _lock_counting_flashlight(locked: bool) -> void:
	var player := _find_player() as Player
	if is_instance_valid(player): player.flashlight_ctrl.locked = locked
