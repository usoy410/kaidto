extends Node
## Routes one proximity interaction to dialogue, game invitations, or existing world actions.

const REACH := 72.0

@onready var world := get_parent()
@onready var player: Player = world.get_node("Player")
@onready var taguan: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
@onready var agawan: Node = world.get_node("AgawanRecruitment")
@onready var tumbang: Node = world.get_node("TumbangRecruitment")

var actor: Node2D
var overlay: CanvasLayer
var backdrop: ColorRect
var content: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func handles_playmates() -> bool:
	return taguan.phase == TaguanMatchCoordinator.MatchPhase.IDLE

func try_open() -> bool:
	if is_instance_valid(overlay): return true
	if not handles_playmates() or get_tree().paused: return false
	var candidates := world.get_node("Playmates").get_children()
	var companions := world.get_node_or_null("PartyCompanions")
	for resident in world.get_node("BarrioLife").residents:
		if agawan.accepts(resident): candidates.append(resident)
	var distance := REACH
	for candidate in candidates:
		if not candidate.is_visible_in_tree(): continue
		var gap: float = player.global_position.distance_to(candidate.global_position)
		# Leave room to approach someone new while companions stand nearby.
		if companions != null and companions.is_following(candidate) and gap > 34.0: continue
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

func _choice(caption: String, action: Callable, primary := false) -> void:
	var button := MenuStyle.button(caption, primary)
	button.pressed.connect(action)
	content.add_child(button)

func _show_actions() -> void:
	_page(actor.playmate_name if actor is Playmate else actor.greeting_name)
	_choice("Talk", _talk)
	_choice("Play", _show_games, true)
	_choice("Close", _close)

func _talk() -> void:
	var contact := actor
	_close()
	if contact is Playmate:
		contact.interactor.show_dialogue("Kumusta? Ang saya dito sa baryo!")
	else:
		contact.greet()

func _show_games() -> void:
	_page("Play")
	if actor is Playmate:
		_choice("Taguan", _show_taguan)
	for game in [agawan, tumbang]:
		if game.accepts(actor) or game.is_ready():
			_choice("%s · %d/%d" % [game.game_name, game.roster.size() + 1, game.party_size], _show_party.bind(game))
	_choice("Back", _show_actions)

func _show_taguan() -> void:
	var playmate := actor as Playmate
	var can_invite: bool = playmate.interactor.is_night_time()
	_page("Taguan", "Invite your friends, then interact with a Base Tree." if can_invite else "Taguan starts after 6:00 PM.")
	if can_invite: _choice("Invite", _invite_taguan, true)
	_choice("Back", _show_games)

func _invite_taguan() -> void:
	var playmate := actor as Playmate
	_close()
	playmate.interactor.interact(player)

func _show_party(game: Node) -> void:
	var progress := "%d/%d players ready" % [game.roster.size() + 1, game.party_size]
	var needed := "Invite the four playmates and Lino. Follow the Agawan Base sign on the north path to the clearing." if game == agawan else "Invite two playmates."
	var objective := "Touch the opposing tree to win." if game == agawan else "Knock down the can, retrieve your slipper, and get back over the chalk line."
	_page(game.game_name, progress + "\n" + (objective if game.is_ready() else needed))
	if game.is_ready():
		_choice("Start %s" % game.game_name, _start.bind(game), true)
	elif not game.roster.has(actor) and game.accepts(actor):
		_choice("Invite", _invite.bind(game), true)
	else:
		_choice("Keep inviting", _close, true)
	_choice("Back", _show_games)
	_choice("Close", _close)

func _invite(game: Node) -> void:
	game.invite(actor)
	if game.is_ready():
		_show_party(game)
	else:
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
	if resume_barrio: get_tree().paused = false

func _input(event: InputEvent) -> void:
	if is_instance_valid(overlay) and event.is_action_pressed("ui_cancel"):
		get_tree().root.set_input_as_handled()
		_close()

func _exit_tree() -> void:
	_close()
