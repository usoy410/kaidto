extends CanvasLayer

signal returned(ended: bool)
signal completed(rewards: Dictionary)

const Match = preload("res://scenes/minigames/tumbang/preso_match.gd")
const Court = preload("res://scenes/minigames/tumbang/preso_court.gd")
const NO_DRAG := -2

enum Stage { RULES, LIVE, PAUSE, DECISION, RESULTS }

var game := Match.new()
var roster: Array[String] = []
var stage := Stage.RULES
var ui: ColorRect
var board: Control
var court: Node2D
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
	roster = names.duplicate()
	game.setup(roster)
	_build()
	court.setup(game, art)
	game.notice.connect(_notice)
	game.close_tag.connect(_honesty)
	game.finished.connect(_results)
	if not show_rules:
		_start()
		return
	var panel := _dialog("Tumbang Preso", "First, toss toward the toe line. The farthest slipper picks the tayá.\n\nThrow at the can from behind the line. Pick up your pamato and run back. The tayá can tag you after pickup, once the can is back upright. If you get tagged, you become tayá.")
	MenuStyle.action_button(panel, "Start round [Enter]", _start, true)
	MenuStyle.action_button(panel, "Return to Barangay [Esc]", _leave)

func _build() -> void:
	ui = ColorRect.new()
	ui.color = Color("342a20")
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board = Control.new()
	board.clip_contents = true
	board.gui_input.connect(_aim_input)
	board.resized.connect(_fit_court)
	ui.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	court = Court.new()
	board.add_child(court)
	_fit_court.call_deferred()
	time_label = MenuStyle.overlay_label(ui, "Choose the tayá", 26, false, 12)
	var actions := MenuStyle.court_action_bar(ui)
	toss_button = MenuStyle.action_button(actions, "Throw [F]", _quick_toss, true)
	dash_button = MenuStyle.action_button(actions, "Dash [Shift]", _dash)
	roll_button = MenuStyle.action_button(actions, "Roll [Space]", _roll)
	MenuStyle.action_button(actions, "Pause [Esc]", _pause)
	tip = MenuStyle.overlay_label(ui, "", 22, true, -94)

func _fit_court() -> void:
	if not is_instance_valid(court): return
	if drag_id != NO_DRAG: _cancel_aim()
	var factor := maxf(0.001, minf(board.size.x / Court.SIZE.x, board.size.y / Court.SIZE.y))
	court.scale = Vector2.ONE * factor
	court.position = (board.size - Court.SIZE * factor) * 0.5
	court.fit_ground(board.size)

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
	_notice("Aim for the toe line. The farthest toss becomes tayá.")

func _movement() -> Vector2:
	if drag_id != NO_DRAG: return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

func _physics_process(delta: float) -> void:
	if stage != Stage.LIVE: return
	game.tick(delta, _movement())
	court.update_actors()
	if stage != Stage.LIVE: return
	if drag_id != NO_DRAG and not _can_aim(): _cancel_aim()
	var seconds := ceili(game.remaining)
	if game.phase == Match.Phase.SELECTION:
		time_label.text = "Choose the tayá"
	else:
		time_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
		if game.thrower >= 0:
			time_label.text += " · %s's throw" % game.runners[game.thrower].title
	var player: Match.Runner = game.runners[0]
	toss_button.disabled = not _can_aim()
	toss_button.text = "Toss [F]" if game.phase == Match.Phase.SELECTION else "Throw [F]"
	dash_button.disabled = not game.can_evade() or player.dash_cd > 0.0 or player.roll > 0.0
	roll_button.disabled = not game.can_evade() or player.roll_cd > 0.0
	dash_button.text = "Dash %ds" % ceili(player.dash_cd) if player.dash_cd > 0.0 else "Dash [Shift]"
	roll_button.text = "Roll %ds" % ceili(player.roll_cd) if player.roll_cd > 0.0 else "Roll [Space]"
	message -= delta
	if drag_id != NO_DRAG:
		tip.text = "Release to toss. Pull back to the starting point to cancel."
	elif message <= 0.0:
		_update_tip()

func _update_tip() -> void:
	if game.phase == Match.Phase.SELECTION:
		tip.text = "Aim for the toe line. The farthest toss becomes tayá."
		if game.thrower > 0: tip.text = "%s aims for the toe line." % game.runners[game.thrower].title
	elif game.taya == 0:
		match game.can_state:
			Match.CanState.FALLEN:
				tip.text = "Go to the fallen can and bring it back to the circle." if game.can_position.distance_to(Match.CAN) > Match.CAN_ZONE_RADIUS else "You are tayá. Stand beside the fallen can to reset it."
			Match.CanState.CARRYING: tip.text = "Bring the can to the circle and stand there to set it upright."
			Match.CanState.UPRIGHT: tip.text = "You are tayá. Tag marked hitters before the toe line."
	elif game.is_returning(0):
		tip.text = "Get back behind the highlighted toe line."
	elif _can_aim():
		tip.text = "Your call: throw your spare or retrieve the marked pamato." if game.has_thrown(0) else "Your turn. Drag back and release, or press F to throw."
	elif game.has_thrown(0):
		tip.text = "Pick up your marked pamato. The tayá can tag after pickup if the can stands."
	elif game.thrower >= 0:
		tip.text = "%s's turn to throw." % game.runners[game.thrower].title

func _can_aim() -> bool:
	return stage == Stage.LIVE and game.can_throw(0)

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
		var panel := _dialog("Sandali muna", "The round clock is paused.")
		MenuStyle.action_button(panel, "Resume [Enter / Esc]", _pause, true)
		MenuStyle.action_button(panel, "Return to Barangay [R]", _leave)

func _honesty() -> void:
	_cancel_aim()
	stage = Stage.DECISION
	var panel := _dialog("A close tag", "%s brushed past you and called taya. Did you feel the tag?" % game.runners[game.taya].title)
	MenuStyle.action_button(panel, "Admit the tag [Y]", _answer.bind(true), true)
	MenuStyle.action_button(panel, "Deny the tag [N]", _answer.bind(false))

func _answer(admit: bool) -> void:
	modal.hide()
	stage = Stage.LIVE
	game.resolve_call(admit)

func _results() -> void:
	stage = Stage.RESULTS
	_cancel_aim()
	var points := {"honesty": 5 if game.admitted > 0 else 0, "fair_play": 5 if game.clean_returns > 0 else 0, "sportsmanship": 5}
	completed.emit(points)
	var panel := _dialog("Session complete", "Your can hits: %d\nSafe retrievals: %d\n\nGMRC\nHonesty +%d\nFair Play +%d\nSportsmanship +%d" % [game.can_hits, game.clean_returns, points.honesty, points.fair_play, points.sportsmanship])
	MenuStyle.action_button(panel, "Keep playing [F]", _replay, true)
	MenuStyle.action_button(panel, "End game [Enter / Esc]", _leave)

func _replay() -> void:
	if stage != Stage.RESULTS: return
	game.setup(roster)
	court.update_actors()
	_start()

func _leave() -> void:
	hide()
	returned.emit(stage == Stage.RESULTS)
	queue_free()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match stage:
		Stage.RULES:
			match key:
				KEY_ENTER, KEY_KP_ENTER: _start()
				KEY_ESCAPE: _leave()
				_: return
		Stage.PAUSE:
			match key:
				KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE: _pause()
				KEY_R: _leave()
				_: return
		Stage.DECISION:
			match key:
				KEY_Y: _answer(true)
				KEY_N: _answer(false)
				KEY_ESCAPE: pass
				_: return
		Stage.RESULTS:
			match key:
				KEY_F: _replay()
				KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE: _leave()
				_: return
		Stage.LIVE:
			match key:
				KEY_ESCAPE: _pause()
				KEY_F: _quick_toss()
				KEY_SHIFT: _dash()
				KEY_SPACE: _roll()
				_: return
	get_viewport().set_input_as_handled()
