class_name TaguanMatchCoordinator
extends Node2D

## Master Coordinator for Taguan (Hide & Seek) in Project Kaidto.
##
## Orchestrates the full lifecycle of a Taguan match:
## 1. Designates the active Base Tree and assigns the Seeker (Taya) role.
## 2. Executes the 15-second rhythmic "Tagu-taguan" chant countdown while hiders scatter.
## 3. Activates the Seeker AI vision cone and coordinates patrol, spotting, and base sprints.
## 4. Resolves "Save!" vs "Bong!" tags and updates GMRC values and NPC friendship trust.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")
const TaguanHUDScript = preload("res://scenes/minigames/taguan/taguan_hud.gd")
const MaibaTayaLogicScript = preload("res://scenes/minigames/taguan/maiba_taya_logic.gd")
const MaibaTayaHUDScript = preload("res://scenes/minigames/taguan/maiba_taya_hud.gd")

## Emitted when Maiba Taya ritual begins to choose the Seeker.
signal maiba_taya_started(candidates: Array[Node2D])

## Emitted when Maiba Taya concludes and a Seeker is decided.
signal seeker_chosen(seeker: Node2D)

## Emitted when a Taguan match officially starts at the designated base tree.
signal match_started(base_spot: Area2D, taya: Node2D)

## Emitted on each second of the counting chant.
signal count_tick(remaining_seconds: int, chant_line: String)

## Emitted when the Seeker attempts to step outside the Base circle during the counting countdown.
signal seeker_cheat_warning(seeker: Node2D)

## Emitted when the countdown concludes and the seeking phase begins.
signal seeking_started()

## Emitted when the Seeker spots a hider.
signal hider_spotted(seeker: Node2D, hider: Node2D)

## Emitted when a hider reaches the base tree and saves themselves.
signal hider_saved(hider: Node2D, is_save_all: bool)

## Emitted when a hider is caught and "Bong-ed" by the Seeker.
signal hider_caught(hider: Node2D)

## Emitted when all hiders have either saved or been caught, concluding the match.
signal match_concluded(saved_count: int, caught_count: int)

## Match lifecycle states.
enum MatchPhase {
	IDLE,
	MAIBA_TAYA,
	COUNTING,
	SEEKING,
	ROUND_OVER,
}

@export_group("Match Settings")
## Total duration in seconds for the hiding chant phase.
@export var counting_duration: int = 15

## Currently active phase of the Taguan match.
var phase: MatchPhase = MatchPhase.IDLE

## The active base tree where counting occurs and where hiders tag to "Save!".
var active_base: Area2D = null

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

## Hider currently being actively pursued to the base by the Seeker.
var current_chase_target: Node2D = null

## Maiba Taya active state variables
var maiba_candidates: Array[Node2D] = []
var maiba_all_participants: Array[Node2D] = []
var maiba_round: int = 1
var _maiba_pending_participants: Array[Node2D] = []

## Seeker look-around scanning and patrol investigation variables.
var _seeker_scan_timer: float = 0.0
var _seeker_is_scanning: bool = false
var _patrol_spots_visited: int = 0
var _sneak_attempt_timer: float = 3.0

## Countdown timer remaining seconds.
var _countdown_seconds: int = 15

## Accumulated delta timer for 1-second counting cadence.
var _tick_timer: float = 0.0

## Cooldown debounce timer for Seeker cheating boundary warnings.
var _taya_cheat_warning_timer: float = 0.0

## Number of times the Seeker attempted to leave the base circle during counting.
var cheat_warning_count: int = 0

## Reference to the HUD interface widget.
@onready var hud: Control = get_node_or_null("CanvasLayer/TaguanHUD") if has_node("CanvasLayer/TaguanHUD") else get_node_or_null("TaguanHUD")

## Reference to the Maiba Taya selection HUD.
@onready var maiba_hud: Control = get_node_or_null("CanvasLayer/MaibaTayaCircleScene") if has_node("CanvasLayer/MaibaTayaCircleScene") else (get_node_or_null("CanvasLayer/MaibaTayaHUD") if has_node("CanvasLayer/MaibaTayaHUD") else get_node_or_null("MaibaTayaHUD"))


## Ensures HUD reference is resolved.
func _ensure_hud() -> void:
	if hud == null and has_node("CanvasLayer/TaguanHUD"):
		hud = get_node_or_null("CanvasLayer/TaguanHUD")
	if hud == null:
		hud = get_node_or_null("TaguanHUD")
	if maiba_hud == null and has_node("CanvasLayer/MaibaTayaCircleScene"):
		maiba_hud = get_node_or_null("CanvasLayer/MaibaTayaCircleScene")
	if maiba_hud == null and has_node("CanvasLayer/MaibaTayaHUD"):
		maiba_hud = get_node_or_null("CanvasLayer/MaibaTayaHUD")
	if maiba_hud == null:
		maiba_hud = get_node_or_null("MaibaTayaCircleScene")
	if maiba_hud == null:
		maiba_hud = get_node_or_null("MaibaTayaHUD")


## Reference to DayNightCycle in the scene.
var _day_night_cycle: DayNightCycle = null


## Discovers or retrieves the DayNightCycle from the scene tree.
func _get_day_night_cycle() -> DayNightCycle:
	if _day_night_cycle == null:
		_day_night_cycle = NodeUtils.find_day_night_cycle(self)
	return _day_night_cycle


## Checks whether it is nocturnal hours where Taguan is culturally played.
## Defaults to true if DayNightCycle is absent (e.g. in headless unit tests).
func is_night_time() -> bool:
	var dnc := _get_day_night_cycle()
	if dnc == null:
		return true
	return dnc.is_night()


func _ready() -> void:
	_ensure_hud()
	var dnc := _get_day_night_cycle()
	if dnc != null and not dnc.night_started.is_connected(_on_night_started):
		dnc.night_started.connect(_on_night_started)

	_connect_base_spots()
	_connect_playmates()


func _on_night_started() -> void:
	if phase == MatchPhase.IDLE and active_base == null:
		_notify_hud("Maliwanag ang Buwan!", "Puwede nang mag-Taguan! Pumili ng Base Tree sa malalaking puno.")


## Discovers and connects to all Base Tree spots via group, Props container, or siblings.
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
		if spot is BaseSpotScript:
			_connect_base_spot(spot)


func _physics_process(delta: float) -> void:
	if _taya_cheat_warning_timer > 0.0:
		_taya_cheat_warning_timer -= delta

	match phase:
		MatchPhase.COUNTING:
			_process_counting_cadence(delta)
			_process_counting_boundary(delta)
		MatchPhase.SEEKING:
			_process_seeking_phase(delta)


## Initiates a new Taguan match with the designated base tree and participants.
func start_match(base: Area2D, chosen_taya: Node2D, participants: Array[Node2D]) -> void:
	if base == null or chosen_taya == null or participants.is_empty():
		return

	active_base = base
	active_base.is_game_active = true
	_connect_base_spot(active_base)

	taya = chosen_taya
	hiders.clear()
	saved_hiders.clear()
	caught_hiders.clear()
	current_chase_target = null

	for p in participants:
		if p != taya:
			hiders.append(p)

	# Enter COUNTING phase
	phase = MatchPhase.COUNTING
	_countdown_seconds = counting_duration
	_tick_timer = 0.0
	_taya_cheat_warning_timer = 0.0
	cheat_warning_count = 0

	# Configure Taya: position inside base circle facing tree with eyes covered
	if taya is PlaymateScript:
		taya.taguan_state = PlaymateScript.TaguanState.HIDING
		taya.global_position = active_base.global_position + Vector2(0, 16)
		taya.facing_direction = Direction8.FacingDirection.NORTH
		taya.stop_movement()
	elif taya != null:
		taya.global_position = active_base.global_position + Vector2(0, 16)
		if "facing_direction" in taya:
			taya.facing_direction = Direction8.FacingDirection.NORTH

	# Instruct NPC hiders to autonomously scatter to nearby hiding spots
	_scatter_npc_hiders()

	# Display HUD
	if hud != null:
		hud.set_hud_visible(true)
		hud.update_timer(_countdown_seconds)
		hud.update_chant("Tagu-taguan, maliwanag ang buwan!")
		_update_hud_status()

	match_started.emit(active_base, taya)


## Connects interaction and selection signals from a base tree spot.
func _connect_base_spot(spot: Area2D) -> void:
	if not spot.base_selected.is_connected(_on_base_selected):
		spot.base_selected.connect(_on_base_selected)
	if not spot.base_tagged.is_connected(_on_base_tagged):
		spot.base_tagged.connect(_on_base_tagged)


## Handles player walking up and selecting a base tree in the open world.
func _on_base_selected(spot: Area2D) -> void:
	active_base = spot
	_connect_playmates()
	# Direct any invited playmates to gather near the designated base tree
	for pm in invited_playmates:
		if pm != null and pm.has_method("move_to"):
			var offset := Vector2(randf_range(-25.0, 25.0), randf_range(20.0, 35.0))
			pm.move_to(active_base.global_position + offset, false)

	# When the base is selected, trigger the Maiba Taya seeker selection!
	if phase == MatchPhase.IDLE:
		_trigger_game_start_from_base()


## Handles any participant (Player or NPC) interacting with the base tree.
func _on_base_tagged(actor: Node2D) -> void:
	if phase == MatchPhase.IDLE:
		# Player interacted with active base outside active match: trigger game start!
		_trigger_game_start_from_base(actor)
		return
	elif phase == MatchPhase.MAIBA_TAYA:
		# If in Maiba Taya phase and player interacts, prompt selection if not chosen
		_prompt_maiba_taya_round()
		return

	if phase != MatchPhase.SEEKING:
		return

	if actor == taya:
		# Seeker touched base first! Catch the active chase target
		if current_chase_target != null and not caught_hiders.has(current_chase_target):
			_catch_hider(current_chase_target)
	elif hiders.has(actor) and not saved_hiders.has(actor):
		# Hider touched base! Save them
		_save_hider(actor)
		if actor == current_chase_target:
			current_chase_target = null


## Automatically connects to all Playmate interaction signals across the barrio.
func _connect_playmates() -> void:
	var nodes: Array[Node] = []
	if is_inside_tree() and get_tree() != null:
		nodes.append_array(get_tree().get_nodes_in_group("playmates"))
	if get_parent() != null:
		var pm_container = get_parent().get_node_or_null("Playmates")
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


## Triggered when the player approaches and invites an individual Playmate.
func _on_playmate_invited(playmate: Node2D) -> void:
	if not invited_playmates.has(playmate):
		invited_playmates.append(playmate)

	# Direct playmate toward active base tree if already selected
	if active_base != null and playmate.has_method("move_to"):
		var offset := Vector2(randf_range(-25.0, 25.0), randf_range(20.0, 35.0))
		playmate.move_to(active_base.global_position + offset, false)

	var pname: String = playmate.get("playmate_name") if playmate.get("playmate_name") != null else playmate.name
	if invited_playmates.size() >= 3:
		_notify_hud("Kumpleto na ang kalaro!", "Pumunta sa Base Tree para magsimula!")
	else:
		_notify_hud("Niyaya si %s!" % [pname], "Kalaro: %d/3" % [invited_playmates.size()])


## Broadcasts notification message to the hanging wooden signboard HUD if available.
func _notify_hud(title: String, subtitle: String = "") -> void:
	var hud_nodes: Array[Node] = []
	if is_inside_tree() and get_tree() != null:
		hud_nodes.append_array(get_tree().get_nodes_in_group("hud"))
	elif get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling.is_in_group("hud") or sibling.has_method("show_notification"):
				hud_nodes.append(sibling)

	for h in hud_nodes:
		if h.has_method("show_notification"):
			h.show_notification(title, subtitle)
			return


## Starts a Taguan round from the active base tree, gathering all barrio friends.
func _trigger_game_start_from_base(trigger_actor: Node2D = null) -> void:
	if active_base == null:
		return

	if not is_night_time():
		_notify_hud("Sa gabi pa ang Taguan!", "Hintaying sumapit ang 6:00 PM bago magsimula.")
		return

	_connect_playmates()

	var available_playmates: Array[Node2D] = []
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("playmates"):
			if node is Node2D and not available_playmates.has(node):
				available_playmates.append(node)

	# Check parent container / siblings (world level or test suite)
	if get_parent() != null:
		for sibling in get_parent().get_children():
			if (sibling is PlaymateScript or sibling.has_node("PlaymateInteractor")) and not available_playmates.has(sibling):
				available_playmates.append(sibling)
			elif sibling.name == "Playmates":
				for pm in sibling.get_children():
					if not available_playmates.has(pm):
						available_playmates.append(pm)

	# Also incorporate any individually tracked playmates
	for pm in invited_playmates:
		if pm is Node2D and not available_playmates.has(pm):
			available_playmates.append(pm)

	if available_playmates.is_empty():
		return

	# Mark all as invited
	for pm in available_playmates:
		if not invited_playmates.has(pm):
			invited_playmates.append(pm)
		if pm.has_method("set"):
			pm.set("is_invited", true)

	# Discover player in tree
	var player_node: Node2D = null
	if is_inside_tree():
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node2D:
			player_node = players[0]
	if player_node == null and trigger_actor != null:
		player_node = trigger_actor
	if player_node == null and get_parent() != null:
		player_node = get_parent().get_node_or_null("Player")

	var participants: Array[Node2D] = []
	participants.append_array(available_playmates)
	if player_node != null and not participants.has(player_node):
		participants.append(player_node)

	start_maiba_taya_selection(active_base, participants)


## Initiates the traditional Filipino "Maiba Taya" ritual to determine who will be the Seeker.
## All gathered characters participate by revealing palm up (Tihaya) or palm down (Taob).
## The unique minority candidate(s) remain while the majority are declared safe,
## continuing until exactly 1 unique candidate is left to become the Seeker (Taya).
func start_maiba_taya_selection(base: Area2D, participants: Array[Node2D]) -> void:
	if base == null or participants.is_empty():
		return

	active_base = base
	_connect_base_spot(active_base)
	_ensure_hud()

	phase = MatchPhase.MAIBA_TAYA
	maiba_all_participants = participants.duplicate()
	maiba_candidates = participants.duplicate()
	maiba_round = 1
	_maiba_pending_participants = participants.duplicate()

	maiba_taya_started.emit(maiba_candidates)

	# Direct participants to circle around the active base
	_position_participants_around_base(participants)

	# Present the Maiba Taya HUD
	_prompt_maiba_taya_round()


## Arranges participants in a cozy circle around the Base Tree for the Maiba Taya ritual.
func _position_participants_around_base(participants: Array[Node2D]) -> void:
	if active_base == null:
		return
	var base_pos: Vector2 = active_base.global_position
	var count := participants.size()
	for i in range(count):
		var p := participants[i]
		if p is PlaymateScript:
			var angle := (float(i) / float(count)) * TAU
			var slot_pos := base_pos + Vector2(cos(angle), sin(angle)) * 48.0
			p.move_to(slot_pos, false)
			p.facing_direction = Direction8.from_vector(base_pos - slot_pos)


## Prompts the current round of Maiba Taya.
func _prompt_maiba_taya_round() -> void:
	_ensure_hud()
	var player_node := _find_player()
	var is_player_candidate: bool = maiba_candidates.has(player_node)

	if maiba_hud != null:
		if not maiba_hud.player_choice_selected.is_connected(_on_maiba_player_choice):
			maiba_hud.player_choice_selected.connect(_on_maiba_player_choice)
		maiba_hud.setup_participants(maiba_candidates, maiba_all_participants)
		maiba_hud.show_selection_prompt(is_player_candidate, maiba_round)

	if not is_player_candidate:
		# Player is already safe! Simulate NPC candidate choices automatically
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(1.2).timeout.connect(func():
				_resolve_maiba_round_with_choices(0)
			)
		else:
			# In headless non-tree mode, schedule via idle frame or timer
			call_deferred("_resolve_maiba_round_with_choices", 0)


## Receives player's choice from the on-screen buttons (0 = Down / Taob, 1 = Up / Tihaya).
func _on_maiba_player_choice(choice: int) -> void:
	_resolve_maiba_round_with_choices(choice)


## Resolves choices for all current candidates and processes elimination or Seeker declaration.
func _resolve_maiba_round_with_choices(player_choice: int) -> void:
	var player_node := _find_player()
	var choices: Dictionary = {}

	for c in maiba_candidates:
		if c == player_node:
			choices[c] = player_choice
		else:
			# NPC autonomous choice: 50/50 palm up vs down
			choices[c] = MaibaTayaLogicScript.PALM_UP if (randf() < 0.5) else MaibaTayaLogicScript.PALM_DOWN

	var round_result := MaibaTayaLogicScript.resolve_round(maiba_candidates, choices)

	# Update HUD with visual hand icons and result status
	if maiba_hud != null:
		maiba_hud.display_round_result(round_result, maiba_all_participants)

	# Dialogue chatter from participants
	_shout_maiba_reaction(round_result)

	if round_result.seeker != null:
		# Seeker is decided!
		var seeker: Node2D = round_result.seeker
		taya = seeker
		seeker_chosen.emit(seeker)
		var sname := MaibaTayaLogicScript._get_name(seeker)
		_notify_hud("Nahanap ang Taya!", "Si %s ang Taya sa Taguan!" % [sname])

		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(2.2).timeout.connect(func():
				if maiba_hud != null:
					maiba_hud.hide_hud()
				start_match(active_base, seeker, _maiba_pending_participants)
			)
		else:
			if maiba_hud != null:
				maiba_hud.hide_hud()
			start_match(active_base, seeker, _maiba_pending_participants)
	else:
		# Round tied or split: proceed to next round
		maiba_candidates = round_result.remaining.duplicate()
		maiba_round += 1
		if is_inside_tree() and get_tree() != null:
			get_tree().create_timer(1.8).timeout.connect(func():
				_prompt_maiba_taya_round()
			)
		else:
			call_deferred("_prompt_maiba_taya_round")


## Generates authentic barrio childhood reactions based on round outcome.
func _shout_maiba_reaction(round_result: Dictionary) -> void:
	if maiba_candidates.is_empty():
		return
	var speaker: Node2D = null
	for c in maiba_candidates:
		if c != _find_player() and c is PlaymateScript:
			speaker = c
			break
	if speaker == null:
		return
	var inter: Area2D = speaker.get_node_or_null("PlaymateInteractor")
	if inter == null or not inter.has_method("show_dialogue"):
		return

	if round_result.seeker != null:
		if round_result.seeker == speaker:
			inter.show_dialogue("Hala, ako ang taya! Bibilang na 'ko!", 3.0)
		else:
			inter.show_dialogue("Taya ka, %s! Magtago na tayo!" % [MaibaTayaLogicScript._get_name(round_result.seeker)], 3.0)
	elif round_result.is_tie:
		inter.show_dialogue("Aba, pareho! Ulit, ulit!", 2.0)
	else:
		inter.show_dialogue("Ligtas ako! Laban pa kayo!", 2.0)


## Finds the Player node in the scene tree.
func _find_player() -> Node2D:
	for p in maiba_all_participants:
		if p != null and (p.name == "Player" or p.is_in_group("player")):
			return p
	if is_inside_tree():
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node2D:
			return players[0]
	if get_parent() != null:
		return get_parent().get_node_or_null("Player")
	return null


## Computes safe sideline waiting slot coordinates on the side of the active base.
## Caught friends stand on the East sideline (+95px), Saved friends stand on the West sideline (-95px).
## Spaced 32px apart vertically so they never collide or overlap, and kept outside the 80px base tag zone
## so they never obstruct active runners.
func get_sideline_position(is_caught: bool, slot_index: int) -> Vector2:
	if active_base == null:
		return Vector2.ZERO
	var base_pos: Vector2 = active_base.global_position
	# Sideline offset: 95px out to the side (outside the 80px interaction radius and 56px chalk circle)
	var x_offset := 95.0 if is_caught else -95.0
	var y_offset := -28.0 + (slot_index * 32.0)
	var x_stagger := (slot_index % 2) * 16.0 * (1.0 if is_caught else -1.0)
	return base_pos + Vector2(x_offset + x_stagger, y_offset)


## Saves a hider and checks for the special "Save All!" cultural rule.
func _save_hider(hider: Node2D) -> void:
	saved_hiders.append(hider)
	if hider is PlaymateScript:
		hider.taguan_state = PlaymateScript.TaguanState.SAVED
		var slot_idx: int = saved_hiders.size() - 1
		var sideline_pos := get_sideline_position(false, slot_idx)
		hider.move_to(sideline_pos, false)
		hider.facing_direction = Direction8.FacingDirection.EAST

	var remaining := hiders.size() - (saved_hiders.size() + caught_hiders.size())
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
				sh.move_to(get_sideline_position(false, i), false)
				sh.facing_direction = Direction8.FacingDirection.EAST

	if hud != null:
		var banner := "SAVE ALL!" if is_save_all else "SAVE: %s!" % [hider.name]
		hud.update_chant(banner)
		_update_hud_status()

	hider_saved.emit(hider, is_save_all)
	_check_round_end_condition()


## Catches a hider, sending them to the base sideline bench with ample space.
func _catch_hider(hider: Node2D) -> void:
	caught_hiders.append(hider)
	current_chase_target = null

	if hider is PlaymateScript:
		hider.taguan_state = PlaymateScript.TaguanState.CAUGHT
		var slot_idx: int = caught_hiders.size() - 1
		var sideline_pos := get_sideline_position(true, slot_idx)
		hider.move_to(sideline_pos, false)
		hider.facing_direction = Direction8.FacingDirection.WEST

	if hud != null:
		hud.update_chant("BONG %s!" % [hider.name])
		_update_hud_status()

	hider_caught.emit(hider)
	_check_round_end_condition()


## Processes the 1-second counting cadence and displays traditional Filipino chant verses.
func _process_counting_cadence(delta: float) -> void:
	_tick_timer += delta
	if _tick_timer >= 1.0:
		_tick_timer -= 1.0
		_countdown_seconds -= 1

		var chant_line := _get_chant_verse(_countdown_seconds)
		count_tick.emit(_countdown_seconds, chant_line)

		if hud != null:
			hud.update_timer(_countdown_seconds)
			hud.update_chant(chant_line)

		if _countdown_seconds <= 0:
			_begin_seeking_phase()


## Enforces physical base circle boundary restriction on the Seeker during the countdown.
## If the Seeker attempts to exit the base circle or cheat, clamps position and fires HUD warning.
func _process_counting_boundary(_delta: float) -> void:
	if taya == null or active_base == null:
		return

	# If NPC is the Seeker, ensure they remain stationary at base facing north
	if taya is PlaymateScript and taya != _find_player():
		taya.stop_movement()

	var base_pos: Vector2 = active_base.global_position
	var boundary_radius: float = 56.0
	if "chalk_radius" in active_base and float(active_base.chalk_radius) > 0.0:
		boundary_radius = float(active_base.chalk_radius)

	var to_taya: Vector2 = taya.global_position - base_pos
	var dist: float = to_taya.length()

	if dist > boundary_radius:
		# Clamp Seeker strictly inside the chalk boundary circle
		taya.global_position = base_pos + to_taya.normalized() * boundary_radius
		if "velocity" in taya and taya.velocity is Vector2:
			taya.velocity = Vector2.ZERO
		if taya.has_method("stop_movement"):
			taya.stop_movement()

		# Trigger warning notification if debounce cooldown has expired
		if _taya_cheat_warning_timer <= 0.0:
			_taya_cheat_warning_timer = 2.5
			cheat_warning_count += 1
			_notify_hud("Bawal Dumaya!", "Bumalik sa bilog ng Base habang nagbibilang!")
			seeker_cheat_warning.emit(taya)


## Converts remaining seconds into authentic Tagu-taguan chant lines.
func _get_chant_verse(seconds: int) -> String:
	match seconds:
		15, 14:
			return "Tagu-taguan, maliwanag ang buwan!"
		13, 12, 11:
			return "Masarap maglaro sa dilim-diliman..."
		10, 9, 8:
			return "Pag kabilang ko ng sampu, nakatago na kayo!"
		7, 6, 5:
			return "Isa, dalawa, tatlo, apat, lima..."
		4, 3, 2:
			return "Anim, pito, walo, siyam..."
		1:
			return "SAMPU!"
		_:
			return "Nakatago na ba kayo? HETO NA AKO!"


## Transitions the match from counting to active seeking.
func _begin_seeking_phase() -> void:
	phase = MatchPhase.SEEKING
	_seeker_scan_timer = 0.0
	_seeker_is_scanning = false
	_patrol_spots_visited = 0
	_sneak_attempt_timer = 3.0

	# Activate Taya Seeker vision cone
	if taya is PlaymateScript:
		taya.taguan_state = PlaymateScript.TaguanState.TAYA
		if taya.vision_cone != null:
			if not taya.vision_cone.target_spotted.is_connected(_on_taya_spotted_target):
				taya.vision_cone.target_spotted.connect(_on_taya_spotted_target)

	if hud != null:
		hud.update_timer(0)
		hud.update_chant("HANAP NA!")

	seeking_started.emit()


## Triggered when the Seeker's vision cone spots a hider.
func _on_taya_spotted_target(target: Node2D) -> void:
	if phase != MatchPhase.SEEKING or target == taya:
		return

	if hiders.has(target) and not saved_hiders.has(target) and not caught_hiders.has(target):
		current_chase_target = target
		_seeker_is_scanning = false
		hider_spotted.emit(taya, target)

		if hud != null:
			hud.update_chant("BONG %s! Takbuhan sa Base!" % [target.name])

		# Both Seeker and Hider sprint for the base!
		if taya is PlaymateScript:
			taya.move_to(active_base.global_position, true)
		if target is PlaymateScript:
			target.move_to(active_base.global_position, true)


## Coordinates seeking behavior, continuous sight checks, look-around sweeps, and sneaking hiders.
func _process_seeking_phase(delta: float) -> void:
	if taya == null or active_base == null:
		return

	# 1. Continuous Line-of-Sight and Sound Checks
	if taya is PlaymateScript and current_chase_target == null:
		for h in hiders:
			if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
				continue

			# Line-of-sight check via SeekerVisionCone
			if taya.vision_cone != null and taya.vision_cone.can_see_target(h):
				_on_taya_spotted_target(h)
				return

			# Sound / Rustling footsteps check
			if "is_hidden" not in h or not h.is_hidden:
				var is_moving_fast: bool = false
				if "velocity" in h and h.velocity is Vector2:
					is_moving_fast = h.velocity.length_squared() > 1200.0
				elif "is_sprinting" in h:
					is_moving_fast = h.is_sprinting
				if is_moving_fast:
					var dist: float = taya.global_position.distance_to(h.global_position)
					if dist < 120.0:
						var to_h := h.global_position - taya.global_position
						taya.facing_direction = Direction8.from_vector(to_h)
						if taya.vision_cone != null:
							taya.vision_cone.align_to_direction(taya.facing_direction)
						if taya.vision_cone != null and taya.vision_cone.can_see_target(h):
							_on_taya_spotted_target(h)
							return

	# 2. Seeker Patrol & Look-Around Scan
	if taya is PlaymateScript and current_chase_target == null:
		if not taya.has_target:
			if _seeker_is_scanning:
				_seeker_scan_timer -= delta
				if _seeker_scan_timer > 0.8:
					var cur_ang := Direction8.to_angle(taya.facing_direction)
					taya.facing_direction = Direction8.from_vector(Vector2.from_angle(cur_ang - 0.75))
					if taya.vision_cone != null:
						taya.vision_cone.align_to_direction(taya.facing_direction)
				elif _seeker_scan_timer > 0.0:
					var cur_ang := Direction8.to_angle(taya.facing_direction)
					taya.facing_direction = Direction8.from_vector(Vector2.from_angle(cur_ang + 1.5))
					if taya.vision_cone != null:
						taya.vision_cone.align_to_direction(taya.facing_direction)
				else:
					_seeker_is_scanning = false
					var patrol_spot := _find_intelligent_patrol_point()
					if patrol_spot != Vector2.ZERO:
						taya.move_to(patrol_spot, false)
			else:
				_seeker_is_scanning = true
				_seeker_scan_timer = randf_range(1.4, 2.2)
				_patrol_spots_visited += 1

	# 3. Sneak-to-Base Mechanic for NPC Hiders
	_sneak_attempt_timer -= delta
	if _sneak_attempt_timer <= 0.0:
		_sneak_attempt_timer = randf_range(4.0, 7.0)
		if taya != null and active_base != null:
			var taya_dist_base := taya.global_position.distance_to(active_base.global_position)
			if taya_dist_base > 130.0:
				for h in hiders:
					if h is PlaymateScript and not saved_hiders.has(h) and not caught_hiders.has(h):
						if h != current_chase_target and not h.has_target:
							if randf() < 0.45:
								h.move_to(active_base.global_position, true)
								break


## Autonomously scatters NPC hiders to nearby bushes or obstacles during the hiding phase.
func _scatter_npc_hiders() -> void:
	var bushes: Array[Node] = []
	if is_inside_tree():
		bushes = get_tree().get_nodes_in_group("bushes")
	var bush_index := 0

	for h in hiders:
		if h is PlaymateScript:
			h.taguan_state = PlaymateScript.TaguanState.HIDING
			var target_pos: Vector2

			if bush_index < bushes.size() and bushes[bush_index] is Node2D:
				target_pos = bushes[bush_index].global_position
				bush_index += 1
			else:
				# Scatter outward in a circle
				var angle := randf() * TAU
				var dist := randf_range(120.0, 200.0)
				target_pos = active_base.global_position + Vector2(cos(angle), sin(angle)) * dist

			h.move_to(target_pos, true)


## Intelligently finds a hiding spot (bush, tree, perimeter) or returns to guard the base tree.
func _find_intelligent_patrol_point() -> Vector2:
	if active_base == null:
		return Vector2.ZERO

	# Every 3rd patrol, return toward the base tree to check approaches
	if _patrol_spots_visited % 3 == 0:
		var guard_offset := Vector2(randf_range(-35.0, 35.0), randf_range(20.0, 45.0))
		return active_base.global_position + guard_offset

	# Check candidate bushes in the barrio
	var bushes: Array[Node] = []
	if is_inside_tree():
		bushes = get_tree().get_nodes_in_group("bushes")

	var valid_bushes: Array[Node2D] = []
	for b in bushes:
		var node2d := b as Node2D
		if node2d != null:
			var d := node2d.global_position.distance_to(active_base.global_position)
			if d >= 50.0 and d <= 260.0:
				valid_bushes.append(node2d)

	if not valid_bushes.is_empty():
		var chosen: Node2D = valid_bushes[randi() % valid_bushes.size()]
		var offset := Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
		return chosen.global_position + offset

	# Fallback to sector patrol around the active base
	var angle := randf() * TAU
	var dist := randf_range(70.0, 200.0)
	return active_base.global_position + Vector2(cos(angle), sin(angle)) * dist


## Finds a patrol destination for the Seeker to search.
func _find_random_patrol_point() -> Vector2:
	return _find_intelligent_patrol_point()


## Checks if all hiders have concluded their turns, ending the round.
func _check_round_end_condition() -> void:
	var total_resolved := saved_hiders.size() + caught_hiders.size()
	if total_resolved >= hiders.size():
		_conclude_round()


## Concludes the Taguan round and displays results.
func _conclude_round() -> void:
	phase = MatchPhase.ROUND_OVER
	if active_base != null:
		active_base.is_game_active = false

	var result_text := "PANALO ANG MGA HIDER!" if saved_hiders.size() > caught_hiders.size() else "HULI LAHAT!"
	if hud != null:
		hud.show_round_result(result_text)

	match_concluded.emit(saved_hiders.size(), caught_hiders.size())


## Refreshes the HUD status counter line.
func _update_hud_status() -> void:
	if hud != null:
		var remaining := hiders.size() - (saved_hiders.size() + caught_hiders.size())
		hud.update_status("Nakatago: %d | Ligtas: %d | Huli: %d" % [remaining, saved_hiders.size(), caught_hiders.size()])
