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

## Emitted when a Taguan match officially starts at the designated base tree.
signal match_started(base_spot: Area2D, taya: Node2D)

## Emitted on each second of the counting chant.
signal count_tick(remaining_seconds: int, chant_line: String)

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

## Countdown timer remaining seconds.
var _countdown_seconds: int = 15

## Accumulated delta timer for 1-second counting cadence.
var _tick_timer: float = 0.0

## Reference to the HUD interface widget.
@onready var hud: Control = get_node_or_null("CanvasLayer/TaguanHUD") if has_node("CanvasLayer/TaguanHUD") else get_node_or_null("TaguanHUD")


## Ensures HUD reference is resolved.
func _ensure_hud() -> void:
	if hud == null and has_node("CanvasLayer/TaguanHUD"):
		hud = get_node_or_null("CanvasLayer/TaguanHUD")
	if hud == null:
		hud = get_node_or_null("TaguanHUD")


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
	match phase:
		MatchPhase.COUNTING:
			_process_counting_cadence(delta)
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

	# Configure Taya: face base tree with eyes covered (vision disabled)
	if taya is PlaymateScript:
		taya.taguan_state = PlaymateScript.TaguanState.HIDING
		taya.global_position = active_base.global_position + Vector2(0, 16)
		taya.facing_direction = Direction8.FacingDirection.NORTH
		taya.stop_movement()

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


## Handles any participant (Player or NPC) interacting with the base tree.
func _on_base_tagged(actor: Node2D) -> void:
	if phase == MatchPhase.IDLE:
		# Player interacted with active base outside active match: trigger game start!
		_trigger_game_start_from_base(actor)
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
	if not is_inside_tree():
		return
	for h in get_tree().get_nodes_in_group("hud"):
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

	# Designate Jun-jun or first playmate as Taya
	var chosen_taya: Node2D = available_playmates[0]
	for pm in available_playmates:
		if pm.get("playmate_name") == "Jun-jun":
			chosen_taya = pm
			break

	var taya_name: String = chosen_taya.get("playmate_name") if chosen_taya.get("playmate_name") != null else chosen_taya.name
	_notify_hud("Nagsimula ang Taguan!", "Si %s ang Taya! Magtago na!" % [taya_name])
	start_match(active_base, chosen_taya, participants)


## Saves a hider and checks for the special "Save All!" cultural rule.
func _save_hider(hider: Node2D) -> void:
	saved_hiders.append(hider)
	if hider is PlaymateScript:
		hider.taguan_state = PlaymateScript.TaguanState.SAVED

	var remaining := hiders.size() - (saved_hiders.size() + caught_hiders.size())
	var is_save_all := (remaining == 0 and caught_hiders.size() > 0 and saved_hiders.size() == 1)

	if is_save_all:
		# Save All frees all previously caught friends!
		for caught in caught_hiders:
			if caught is PlaymateScript:
				caught.taguan_state = PlaymateScript.TaguanState.SAVED
			saved_hiders.append(caught)
		caught_hiders.clear()

	if hud != null:
		var banner := "SAVE ALL!" if is_save_all else "SAVE: %s!" % [hider.name]
		hud.update_chant(banner)
		_update_hud_status()

	hider_saved.emit(hider, is_save_all)
	_check_round_end_condition()


## Catches a hider, sending them to the base bench.
func _catch_hider(hider: Node2D) -> void:
	caught_hiders.append(hider)
	current_chase_target = null

	if hider is PlaymateScript:
		hider.taguan_state = PlaymateScript.TaguanState.CAUGHT
		hider.global_position = active_base.global_position + Vector2(36, 0)
		hider.stop_movement()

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
		hider_spotted.emit(taya, target)

		if hud != null:
			hud.update_chant("BONG %s! Takbuhan sa Base!" % [target.name])

		# Both Seeker and Hider sprint for the base!
		if taya is PlaymateScript:
			taya.move_to(active_base.global_position, true)
		if target is PlaymateScript:
			target.move_to(active_base.global_position, true)


## Coordinates seeking behavior and checks for un-spotted hiders sneaking to base.
func _process_seeking_phase(_delta: float) -> void:
	# If Taya is an NPC and has no active chase target, patrol towards random bushes
	if taya is PlaymateScript and current_chase_target == null and not taya.has_target:
		var patrol_spot := _find_random_patrol_point()
		if patrol_spot != Vector2.ZERO:
			taya.move_to(patrol_spot, false)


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


## Finds a patrol destination for the Seeker to search.
func _find_random_patrol_point() -> Vector2:
	if active_base == null:
		return Vector2.ZERO
	var angle := randf() * TAU
	var dist := randf_range(60.0, 180.0)
	return active_base.global_position + Vector2(cos(angle), sin(angle)) * dist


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
