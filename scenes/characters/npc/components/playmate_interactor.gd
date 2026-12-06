class_name PlaymateInteractor
extends Area2D

## Proximity interaction component for barrio playmates in Project Kaidto.
## Manages Player detection, [E] prompts, Tagalog dialogue, and peer invitations (<150 lines).

signal playmate_invited(playmate: Node2D)
signal dialogue_spoken(text: String)

@onready var parent_playmate: Node2D = get_parent() as Node2D
@onready var prompt_badge: Label = $PromptBadge
@onready var dialogue_badge: Label = $DialogueBadge

var is_invited: bool = false:
	set(value):
		is_invited = value
		_update_prompt_text()

var _player_inside: Node2D = null
var _dialogue_tween: Tween
var _dnc: DayNightCycle = null

func _ready() -> void:
	collision_layer = 0; collision_mask = 3
	_ensure_references()
	if prompt_badge != null: prompt_badge.visible = false
	if dialogue_badge != null: dialogue_badge.visible = false
	if not body_entered.is_connected(_on_body_entered): body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited): body_exited.connect(_on_body_exited)
	_get_dnc()

func _physics_process(_delta: float) -> void:
	var player := NodeUtils.find_player(self)
	if player != null:
		var my_pos: Vector2 = global_position if global_position != Vector2.ZERO else position
		var player_pos: Vector2 = player.global_position if player.global_position != Vector2.ZERO else player.position
		var dist := my_pos.distance_to(player_pos)
		if dist <= 56.0 and _player_inside == null: _on_body_entered(player)
		elif dist > 72.0 and _player_inside != null: _on_body_exited(player)

func _ensure_references() -> void:
	if parent_playmate == null: parent_playmate = get_parent() as Node2D
	if prompt_badge == null: prompt_badge = get_node_or_null("PromptBadge")
	if dialogue_badge == null: dialogue_badge = get_node_or_null("DialogueBadge")

func _get_dnc() -> DayNightCycle:
	if _dnc == null or not is_instance_valid(_dnc):
		_dnc = NodeUtils.find_day_night_cycle(self)
		if _dnc != null:
			if not _dnc.night_started.is_connected(_update_prompt_text): _dnc.night_started.connect(_update_prompt_text)
			if not _dnc.morning_started.is_connected(_on_morning): _dnc.morning_started.connect(_on_morning)
	return _dnc

func _on_morning() -> void:
	is_invited = false; _update_prompt_text()
func is_night_time() -> bool:
	var cycle := _get_dnc()
	return cycle == null or cycle.is_night()
func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_inside = body
		if not body.interacted.is_connected(_on_player_interacted): body.interacted.connect(_on_player_interacted)
		_update_prompt_text(); _show_prompt(true)
func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside or body.is_in_group("player") or body.name == "Player":
		if _player_inside != null and _player_inside.interacted.is_connected(_on_player_interacted):
			_player_inside.interacted.disconnect(_on_player_interacted)
		_player_inside = null; _show_prompt(false)
func _on_player_interacted() -> void:
	if _player_inside == null: return
	var menu := _player_inside.get_parent().get_node_or_null("PlaymateMenu")
	if menu != null and menu.handles_playmates(): return
	interact(_player_inside)
func _get_coordinator() -> Node:
	return NodeUtils.find_taguan_coordinator(self)

## Handles [E] / Interact input from player or fellow peer playmate.
func interact(actor: Node2D) -> void:
	_ensure_references()
	var coord: Node = _get_coordinator()
	if coord != null and coord.get("phase") == 3 and coord.get("taya") == actor:
		if coord.has_method("tag_hider_directly"):
			coord.tag_hider_directly(parent_playmate)
			if coord.caught_hiders.has(parent_playmate): show_dialogue("Ayy! Nahuli mo ako!", 2.5)
			_play_prompt_bounce(); return
	if not is_night_time():
		show_dialogue(_get_dialogue("daytime")); _play_prompt_bounce(); return
	if not is_invited:
		is_invited = true
		show_dialogue(_get_dialogue("accept"))
		playmate_invited.emit(parent_playmate)
		if actor != null and (actor.is_in_group("player") or actor.name == "Player"):
			var wander: Node = parent_playmate.get_node_or_null("PlaymateWanderController")
			if wander != null and wander.has_method("try_invite_peer") and is_inside_tree() and get_tree() != null:
				get_tree().create_timer(2.0).timeout.connect(func() -> void:
					if is_instance_valid(wander) and randf() < 0.65: wander.try_invite_peer()
				)
	else:
		show_dialogue(_get_reminder_dialogue())
	_play_prompt_bounce()

func _get_dialogue(cat: String) -> String:
	var n: String = parent_playmate.get("playmate_name") if parent_playmate != null else ""
	if cat == "daytime":
		return "Sa gabi tayo mag-Taguan, 'pag maliwanag ang buwan!" if n == "Jun-jun" else ("Mainit pa sa labas! Mamayang gabi na lang tayo mag-Taguan." if n == "Carlo" else ("Bata pa ako para maglaro sa initan! Sa gabi na lang ang Taguan." if n == "Maya" else "Sa gabi pa puwedeng mag-Taguan!"))
	return "Tara, Taguan tayo! Maghanap ka ng Base Tree!" if n == "Jun-jun" else ("Sige! Saan ang Base natin? Pupunta ako doon." if n == "Carlo" else ("Sali ako! Magtatago ako nang maayos, huwag n'yo 'kong iwan!" if n == "Maya" else "Tara, laro tayo ng Taguan!"))

func _get_reminder_dialogue() -> String:
	if is_inside_tree() and get_tree() != null:
		for s in get_tree().get_nodes_in_group("taguan_base_spots"):
			if s.get("is_active_base"): return "Nandito na ang Base! Pindutin ang [E] sa puno para magsimula!"
	return "Pumili ka na ng Base Tree sa malaking puno!"

## Displays floating speech bubble above character head.
func show_dialogue(text: String, duration: float = 3.5) -> void:
	_ensure_references()
	if dialogue_badge == null: return
	dialogue_badge.text = text; dialogue_badge.visible = true; dialogue_badge.modulate.a = 1.0
	if _dialogue_tween and _dialogue_tween.is_valid(): _dialogue_tween.kill()
	if is_inside_tree():
		_dialogue_tween = create_tween()
		if _dialogue_tween != null:
			_dialogue_tween.tween_interval(duration)
			_dialogue_tween.tween_property(dialogue_badge, "modulate:a", 0.0, 0.4)
			_dialogue_tween.chain().tween_callback(func() -> void: dialogue_badge.visible = false)
	dialogue_spoken.emit(text)

func _update_prompt_text() -> void:
	_ensure_references()
	if prompt_badge == null: return
	var pname: String = "Kalaro"
	if parent_playmate != null:
		var pm_str: String = str(parent_playmate.get("playmate_name"))
		pname = pm_str if not pm_str.is_empty() else parent_playmate.name
	var coord: Node = _get_coordinator()
	if coord != null and coord.get("phase") == 3 and coord.get("taya") == _player_inside:
		prompt_badge.text = ("[E] Bong %s!" % pname) if coord.identification.identified.has(parent_playmate) else "Kilalanin muna · Hold Identify"
	elif _player_inside != null and _player_inside.get_parent().has_node("PlaymateMenu") and (coord == null or coord.phase == TaguanMatchCoordinator.MatchPhase.IDLE):
		prompt_badge.text = "[E] Interact · %s" % pname
	elif is_invited or not is_night_time():
		prompt_badge.text = "[E] Kausapin si %s" % pname
	else:
		prompt_badge.text = "[E] Yayain si %s" % pname

func _show_prompt(visible_state: bool) -> void:
	_ensure_references()
	if prompt_badge != null: prompt_badge.visible = visible_state

func _play_prompt_bounce() -> void:
	if not is_inside_tree() or prompt_badge == null: return
	var tween := create_tween()
	if tween != null:
		tween.tween_property(prompt_badge, "scale", Vector2(1.15, 1.15), 0.08)
		tween.tween_property(prompt_badge, "scale", Vector2.ONE, 0.12)


## Cancel the current speech bubble so round transitions cannot leave stale reactions.
func clear_dialogue() -> void:
	if _dialogue_tween and _dialogue_tween.is_valid(): _dialogue_tween.kill()
	if dialogue_badge != null: dialogue_badge.hide()
