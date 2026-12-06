extends CanvasLayer

signal returned
signal completed(rewards: Dictionary)

const Match = preload("res://scenes/minigames/tumbang/preso_match.gd")
const Court = preload("res://scenes/minigames/tumbang/preso_court.gd")
const JOYSTICK = preload("res://scenes/ui/movement_controller/movement_controller.tscn")
const DASH = preload("res://assets/ui/run_button.png")
const ROLL = preload("res://assets/ui/crayon/agawan/roll.png")
const SLIPPER = preload("res://assets/ui/crayon/tumbang/slipper.png")
const NO_DRAG := -2

enum Stage { RULES, LIVE, PAUSE, DECISION, RESULTS }

var game := Match.new()
var stage := Stage.RULES
var ui: ColorRect
var board: Control
var court: Node2D
var stick: MovementController
var time_label: Label
var tip: Label
var toss_button: Button
var dash_button: Button
var roll_button: Button
var modal: Control
var message := 0.0
var drag_id := NO_DRAG
var drag_origin := Vector2.ZERO

func setup(names: Array[String], art: Array[SpriteFrames], show_rules := true) -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	game.setup(names)
	_build()
	court.setup(game, art)
	game.notice.connect(_notice)
	game.close_tag.connect(_honesty)
	game.finished.connect(_results)
	if not show_rules:
		_start()
		return
	var panel := _dialog("Tumbang Preso", "3 players ready · %s, %s, %s\n%s starts as taya.\n\nPull back on the court and release to throw your pamato at the can. Retrieve it and return behind the chalk line. The taya can tag after a brief warning when the can stands again. If tagged, you become taya.\n\nAs taya, stand by the fallen can to reset it, then catch the thrower before they return." % [names[0], names[1], names[2], names[2]])
	_add_choice(panel, "Start round", _start, true)
	_add_choice(panel, "Return to Barangay", _leave)

func _build() -> void:
	ui = ColorRect.new()
	ui.color = Color("342a20")
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	ui.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 12
	layout.offset_right = -12
	layout.offset_top = 8
	layout.offset_bottom = -8
	var header := HBoxContainer.new()
	layout.add_child(header)
	time_label = MenuStyle.label("03:00 · Kaidto 0 – 0 Barkada", 26)
	time_label.add_theme_color_override("font_color", MenuStyle.PAPER)
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(time_label)
	_add_choice(header, "Pause [Esc]", _pause)
	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.gui_input.connect(_aim_input)
	board.resized.connect(_fit_court)
	layout.add_child(board)
	court = Court.new()
	board.add_child(court)
	_fit_court.call_deferred()
	tip = MenuStyle.label("", 21)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", MenuStyle.PAPER)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.y = 49
	layout.add_child(tip)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(actions)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(167, 167)
	actions.add_child(pad)
	stick = JOYSTICK.instantiate()
	stick.simulate_input_actions = false
	pad.add_child(stick)
	stick.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	stick.position = Vector2.ZERO
	stick.scale = Vector2(0.78, 0.78)
	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_child(buttons)
	toss_button = _add_choice(buttons, "Aim at can [F]", _quick_toss, true)
	toss_button.icon = SLIPPER
	dash_button = _add_choice(buttons, "Dash [Shift]", _dash)
	dash_button.icon = DASH
	roll_button = _add_choice(buttons, "Roll [Space]", _roll)
	roll_button.icon = ROLL

func _fit_court() -> void:
	if drag_id != NO_DRAG: _cancel_aim()
	var factor := maxf(0.001, minf(board.size.x / Court.SIZE.x, board.size.y / Court.SIZE.y))
	court.scale = Vector2.ONE * factor
	court.position = (board.size - Court.SIZE * factor) * 0.5

func _add_choice(container: Control, caption: String, action: Callable, primary := false) -> Button:
	var button := MenuStyle.button(caption, primary)
	button.custom_minimum_size = Vector2(0, 43)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_constant_override("icon_max_width", 22)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	container.add_child(button)
	return button

func _dialog(title: String, body: String) -> VBoxContainer:
	if is_instance_valid(modal): modal.queue_free()
	var shade := ColorRect.new()
	shade.color = Color("21170fbd")
	ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal = shade
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = maxf(220, minf(480, ui.size.x - 60))
	panel.add_child(column)
	column.add_child(MenuStyle.label(title, 34))
	var label := MenuStyle.label(body, 21)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	return column

func _start() -> void:
	if is_instance_valid(modal): modal.hide()
	stage = Stage.LIVE
	_notice("Your turn. Pull back and release to throw.")

func _movement() -> Vector2:
	if drag_id != NO_DRAG: return Vector2.ZERO
	return stick.movement_vector if not stick.movement_vector.is_zero_approx() else Input.get_vector("move_left", "move_right", "move_up", "move_down")

func _physics_process(delta: float) -> void:
	if stage != Stage.LIVE: return
	game.tick(delta, _movement())
	court.update_actors()
	var seconds := ceili(game.remaining)
	time_label.text = "%02d:%02d · Kaidto %d – %d Barkada" % [seconds / 60, seconds % 60, game.scores[0], game.scores[1]]
	toss_button.disabled = not _can_aim()
	var player: Match.Runner = game.runners[0]
	dash_button.disabled = game.thrower != 0 or game.phase != Match.Phase.RETRIEVE or player.dash_cd > 0.0
	roll_button.disabled = game.thrower != 0 or game.phase != Match.Phase.RETRIEVE or player.roll_cd > 0.0
	dash_button.text = "Dash %ds" % ceili(player.dash_cd) if player.dash_cd > 0.0 else "Dash [Shift]"
	roll_button.text = "Roll %ds" % ceili(player.roll_cd) if player.roll_cd > 0.0 else "Roll [Space]"
	message -= delta
	if message > 0.0: return
	if game.taya == 0:
		if not game.can_up:
			tip.text = "You are taya · Stand by the fallen can to reset it."
		elif game.tag_grace > 0.0:
			tip.text = "Can reset · Wait for the gold ring to disappear."
		else:
			tip.text = "You are taya · Tag the thrower before the chalk line."
	elif game.thrower != 0:
		tip.text = "%s's turn · %s is taya." % [game.runners[game.thrower].title, game.runners[game.taya].title]
	elif game.phase == Match.Phase.RETRIEVE:
		if game.has_slipper:
			tip.text = "Get back behind the highlighted chalk line."
		elif not game.can_up:
			tip.text = "Can down · Run to the marked slipper."
		else:
			tip.text = "Run to the marked slipper. Roll to evade a tag."
	elif drag_id != NO_DRAG:
		tip.text = "Release to throw. Bring the drag back to its start to cancel."
	else:
		tip.text = "Your turn · Drag back and release, or tap Aim at can."

func _can_aim() -> bool:
	return stage == Stage.LIVE and game.phase == Match.Phase.AIM and game.thrower == 0

func _aim_input(event: InputEvent) -> void:
	if not _can_aim(): return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var index: int = event.index if event is InputEventScreenTouch else -1
		if event.pressed and drag_id == NO_DRAG:
			drag_id = index
			drag_origin = event.position
		elif not event.pressed and drag_id == index:
			var pull: Vector2 = (drag_origin - event.position) / court.scale.x
			_cancel_aim()
			if not (event is InputEventScreenTouch and event.canceled):
				game.toss(pull)
		board.accept_event()
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var index: int = event.index if event is InputEventScreenDrag else -1
		if drag_id != index: return
		court.aim = (drag_origin - event.position) / court.scale.x
		board.accept_event()

func _cancel_aim() -> void:
	drag_id = NO_DRAG
	court.aim = Vector2.ZERO

func _quick_toss() -> void:
	if _can_aim():
		_cancel_aim()
		game.quick_aim()

func _dash() -> void:
	if stage == Stage.LIVE: game.dash()

func _roll() -> void:
	if stage == Stage.LIVE: game.roll(_movement())

func _notice(caption: String) -> void:
	tip.text = caption
	message = 2.5

func _pause() -> void:
	if stage == Stage.PAUSE:
		modal.hide()
		stage = Stage.LIVE
	elif stage == Stage.LIVE:
		stage = Stage.PAUSE
		_cancel_aim()
		stick.cancel_input()
		var panel := _dialog("Sandali muna", "The round clock is paused.")
		_add_choice(panel, "Resume", _pause, true)
		_add_choice(panel, "Return to Barangay", _leave)

func _honesty() -> void:
	stage = Stage.DECISION
	stick.cancel_input()
	var panel := _dialog("A close tag", "%s brushed past you and called taya. Did you feel the tag?" % game.runners[game.taya].title)
	_add_choice(panel, "Admit the tag", _answer.bind(true), true)
	_add_choice(panel, "Deny the tag", _answer.bind(false))

func _answer(admit: bool) -> void:
	modal.hide()
	stage = Stage.LIVE
	game.resolve_call(admit)

func _results() -> void:
	stage = Stage.RESULTS
	_cancel_aim()
	stick.cancel_input()
	var points := {"honesty": 5 if game.admitted > 0 else 0, "fair_play": 5 if game.clean_returns > 0 else 0, "sportsmanship": 5}
	completed.emit(points)
	var panel := _dialog("Round complete!", "Can hits · Kaidto %d – %d Barkada\nSafe retrievals: %d\n\nGMRC\nHonesty +%d\nFair Play +%d\nSportsmanship +%d" % [game.scores[0], game.scores[1], game.clean_returns, points.honesty, points.fair_play, points.sportsmanship])
	_add_choice(panel, "Return to Barangay", _leave, true)

func _leave() -> void:
	hide()
	returned.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.physical_keycode:
		KEY_ESCAPE: _pause()
		KEY_F: _quick_toss()
		KEY_SHIFT: _dash()
		KEY_SPACE: _roll()
		_: return
	get_viewport().set_input_as_handled()
