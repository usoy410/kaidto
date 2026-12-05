extends CanvasLayer
## The barrio owns the roster. The court runs while exploration is paused.

const Screen = preload("res://scenes/minigames/agawan/agawan_screen.gd")
const PresoScreen = preload("res://scenes/minigames/tumbang/preso_screen.gd")
const REACH := 92.0

@export var tumbang := false

@onready var world := get_parent()
@onready var player: Player = world.get_node("Player")
@onready var taguan: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
@onready var life: Node = world.get_node("BarrioLife")

var roster: Array[Node2D] = []
var totals := {"cooperation": 0, "respect": 0}
var button: Button
var hint: Label
var court_screen: CanvasLayer
var message_time := 0.0
@onready var game_name := "Tumbang Preso" if tumbang else "Agawan Base"
@onready var party_size := 3 if tumbang else 6
@onready var shortcut := "T" if tumbang else "G"

func _ready() -> void:
	layer = 11
	if tumbang: totals = {"honesty": 0, "fair_play": 0, "sportsmanship": 0}
	button = MenuStyle.button("")
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 22)
	button.focus_mode = Control.FOCUS_NONE
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	button.offset_top = 76
	button.offset_bottom = 120
	button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	button.pressed.connect(_invite_or_start)
	hint = MenuStyle.label("", 21)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.offset_top = 124
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color", MenuStyle.PAPER)
	hint.add_theme_constant_override("outline_size", 6)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	_refresh()

func _process(delta: float) -> void:
	message_time = maxf(0.0, message_time - delta)
	_refresh()

func _refresh() -> void:
	button.visible = taguan.phase == TaguanMatchCoordinator.MatchPhase.IDLE
	hint.visible = button.visible
	var count := roster.size() + 1
	var next := _nearest()
	if count == party_size:
		button.text = "Start %s [%s]" % [game_name, shortcut]
	elif next:
		button.text = "%s · Invite %s [%s]" % [game_name, _title(next), shortcut]
	else:
		button.text = "%s [%s] · %d/%d" % [game_name, shortcut, count, party_size]
	button.reset_size()
	var display := custom_viewport as Viewport if custom_viewport != null else get_viewport()
	var viewport_width := display.get_visible_rect().size.x
	var top := (166.0 if viewport_width < 860.0 else 16.0) + (80.0 if tumbang else 0.0)
	button.position = Vector2((viewport_width - button.size.x) * 0.5, top)
	if message_time == 0.0:
		if tumbang:
			hint.text = "Invite two playmates · %d/3" % count if count < party_size else "Three players ready"
		else:
			hint.text = "Invite 4 playmates and Mang Bert." if count < party_size else "Six players ready · 3 vs 3"
	hint.reset_size()
	hint.position = Vector2((viewport_width - hint.size.x) * 0.5, top + button.size.y + 2.0)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == (KEY_T if tumbang else KEY_G):
		if not button.visible: return
		_invite_or_start()
		get_viewport().set_input_as_handled()

func _nearest() -> Node2D:
	var candidates := world.get_node("Playmates").get_children()
	if not tumbang:
		for resident in life.residents:
			if resident.greeting_name == "Mang Bert": candidates.append(resident)
	var best: Node2D
	var distance := REACH
	for candidate in candidates:
		if not candidate.visible or roster.has(candidate): continue
		var gap := player.global_position.distance_to(candidate.global_position)
		if gap < distance:
			distance = gap
			best = candidate
	return best

func _invite_or_start() -> void:
	if taguan.phase != TaguanMatchCoordinator.MatchPhase.IDLE or get_tree().paused: return
	if roster.size() + 1 == party_size:
		_open_court()
		return
	var candidate := _nearest()
	message_time = 3.0
	if candidate == null:
		hint.text = "Get closer to a playmate." if tumbang else "Get closer to a playmate or Mang Bert."
		return
	roster.append(candidate)
	hint.text = "%s joined · %d/%d" % [_title(candidate), roster.size() + 1, party_size]
	if candidate is Playmate: candidate.interactor.show_dialogue("Tara, %s tayo!" % game_name)
	_refresh()

func _title(actor: Node2D) -> String:
	return actor.playmate_name if actor is Playmate else actor.greeting_name

func _open_court() -> void:
	var names: Array[String] = ["Kaidto"]
	var frames: Array[SpriteFrames] = [player.get_node("AnimatedSprite2D").sprite_frames]
	for member in roster:
		names.append(_title(member))
		frames.append(member.animated_sprite.sprite_frames if member is Playmate else member.animation_frames)
	court_screen = PresoScreen.new() if tumbang else Screen.new()
	get_tree().root.add_child(court_screen)
	court_screen.returned.connect(_return_to_barrio, CONNECT_ONE_SHOT)
	court_screen.completed.connect(_award, CONNECT_ONE_SHOT)
	court_screen.setup(names, frames)
	get_tree().paused = true

func _return_to_barrio() -> void:
	court_screen = null
	get_tree().paused = false

func _award(reward: Dictionary) -> void:
	for key in totals:
		totals[key] += reward.get(key, 0)
	var session := get_node_or_null("/root/GameSession")
	if session != null and session.world == world: session.save_now()
	if tumbang:
		hint.text = "GMRC · %d Honesty · %d Fair Play · %d Sportsmanship" % [totals.honesty, totals.fair_play, totals.sportsmanship]
	else:
		hint.text = "Agawan Base GMRC · %d Cooperation · %d Respect" % [totals.cooperation, totals.respect]
	message_time = 5.0

func _exit_tree() -> void:
	if is_instance_valid(court_screen):
		court_screen.queue_free()
		get_tree().paused = false
