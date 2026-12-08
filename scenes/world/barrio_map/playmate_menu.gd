extends Node
## Routes one proximity interaction to dialogue, game invitations, or existing world actions.

const REACH := 72.0

@onready var world := get_parent()
@onready var player: Player = world.get_node("Player")
@onready var taguan: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
@onready var agawan: Node = world.get_node("AgawanRecruitment")
@onready var tumbang: Node = world.get_node("TumbangRecruitment")
@onready var party: PartyCompanions = world.get_node("PartyCompanions")

var actor: Node2D
var pending_greeting: Node2D
var overlay: CanvasLayer
var backdrop: ColorRect
var content: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var play_button := MenuStyle.action_button(world.get_node("DayNightHUD"), "Play [G]", _open_party)
	play_button.name = "PlayButton"
	play_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	play_button.offset_left = -137
	play_button.offset_right = -24
	play_button.offset_top = 88
	play_button.offset_bottom = 130
	play_button.visible = not party.members().is_empty()
	party.member_joined.connect(play_button.show)
	party.disbanded.connect(play_button.hide)

func handles_playmates() -> bool:
	return taguan.phase == TaguanMatchCoordinator.MatchPhase.IDLE

func try_open() -> bool:
	if is_instance_valid(overlay): return true
	if not handles_playmates() or get_tree().paused: return false
	var candidates := world.get_node("Playmates").get_children()
	for resident in world.get_node("BarrioLife").residents:
		if party.accepts(resident): candidates.append(resident)
	var distance := REACH
	for candidate in candidates:
		if not candidate.is_visible_in_tree(): continue
		var gap: float = player.global_position.distance_to(candidate.global_position)
		# Leave room to approach someone new while companions stand nearby.
		if party.is_following(candidate) and gap > 34.0: continue
		if gap < distance:
			distance = gap
			actor = candidate
	if actor == null:
		var playground := world.get_node_or_null("AgawanPlayground")
		return playground != null and playground.try_interact(player)
	for base in get_tree().get_nodes_in_group("taguan_base_spots"):
		if world.is_ancestor_of(base) and base.get_overlapping_bodies().has(player) and base.global_position.distance_to(player.global_position) < distance:
			actor = null
			return false
	_open()
	_show_actions()
	return true

func _open_party() -> void:
	if is_instance_valid(overlay) or not handles_playmates() or get_tree().paused or party.members().is_empty(): return
	_open()
	_show_games()

func _open() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 110
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(overlay)
	backdrop = ColorRect.new()
	backdrop.color = Color("21170f9e")
	overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel())
	center.add_child(panel)
	content = VBoxContainer.new()
	content.custom_minimum_size.x = 280
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	var joystick := world.find_child("MovementController", true, false) as MovementController
	if joystick != null: joystick.cancel_input()
	get_tree().paused = true

func _page(title: String, message := "") -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	content.add_child(MenuStyle.label(title, 32))
	if not message.is_empty():
		var description := MenuStyle.label(message, 21)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(description)

func _choice(caption: String, action: Callable, primary := false) -> Button:
	var button := MenuStyle.button(caption, primary)
	button.pressed.connect(action)
	content.add_child(button)
	return button

func _show_actions() -> void:
	_page(actor.playmate_name if actor is Playmate else actor.greeting_name)
	_choice("Talk", _talk)
	if not party.has_member(actor):
		_choice("Invite to Play", _invite, true)
	_choice("Close", _close)

func _talk() -> void:
	var contact := actor
	_close()
	if contact is Playmate:
		contact.interactor.show_dialogue("Kumusta? Ang saya dito sa baryo!")
	else:
		contact.greet()

func _show_games() -> void:
	var count := party.members().size() + 1
	_page("Play", "Party · %d/%d players" % [count, PartyCompanions.MAX_PLAYERS])
	_choice("Agawan Base · %d/%d" % [count, agawan.minimum_players], _start.bind(agawan), agawan.is_ready()).disabled = not agawan.is_ready()
	_choice("Tumbang Preso · 3–6 players", _start.bind(tumbang), tumbang.is_ready()).disabled = not tumbang.is_ready()
	var taguan_count := taguan.invited_party_playmates().size() + 1
	var night := taguan.is_night_time()
	var taguan_ready := night and taguan_count >= taguan.MIN_PLAYERS
	var taguan_caption := "Taguan · After 6 PM"
	if night:
		taguan_caption = "Taguan · %d players" % taguan_count if taguan_ready else "Taguan · %d/%d" % [taguan_count, taguan.MIN_PLAYERS]
	_choice(taguan_caption, _start_taguan, taguan_ready).disabled = not taguan_ready
	_choice("Keep inviting" if count < PartyCompanions.MAX_PLAYERS else "Close", _close)

func _invite() -> void:
	if not party.invite(actor):
		_page("Party is full", "Up to %d players can play together." % PartyCompanions.MAX_PLAYERS)
		_choice("Close", _close)
		return
	pending_greeting = actor
	actor = null
	_show_games()

func _start_taguan() -> void:
	if taguan.start_from_party(player):
		_close()

func _start(game: Node) -> void:
	if game.start_match(true):
		_close(false)
	else:
		_page(game.game_name, game.start_problem())
		_choice("Back", _show_games)
		_choice("Close", _close)

func _close(resume_barrio := true) -> void:
	if not is_instance_valid(overlay): return
	overlay.hide()
	overlay.queue_free()
	overlay = null
	actor = null
	if resume_barrio:
		get_tree().paused = false
		if is_instance_valid(pending_greeting):
			if pending_greeting is Playmate: pending_greeting.interactor.show_dialogue("Sali ako!")
			else: pending_greeting.speak("Sali ako!")
	pending_greeting = null

func _input(event: InputEvent) -> void:
	if is_instance_valid(overlay) and event.is_action_pressed("ui_cancel"):
		get_tree().root.set_input_as_handled()
		_close()
	elif event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode) == KEY_G:
		_open_party()
		if is_instance_valid(overlay):
			get_viewport().set_input_as_handled()
			get_window().set_input_as_handled()

func _exit_tree() -> void:
	pending_greeting = null
	_close()
