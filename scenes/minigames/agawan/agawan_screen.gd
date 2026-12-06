extends CanvasLayer

signal returned
signal completed(rewards: Dictionary)

const Match = preload("res://scenes/minigames/agawan/agawan_match.gd")
const Court = preload("res://scenes/minigames/agawan/agawan_court.gd")
const JOYSTICK = preload("res://scenes/ui/movement_controller/movement_controller.tscn")
const RUN_ICON = preload("res://assets/ui/run_button.png")

const ROLL_ICON = preload("res://assets/ui/crayon/agawan/roll.png")
const RALLY_ICON = preload("res://assets/ui/crayon/agawan/rally.png")

const TAG_HOLD := 0.32
const TAG_PAN_END := 0.70
const TAG_LINE_HOLD := 1.04
const TAG_END := 1.36

enum Stage { RULES, COUNTDOWN, LIVE, TAG, PAUSED, RESULT }

class TagMoment:
	var tagger: Match.Runner
	var target: Match.Runner
	var spot: Vector2

	func _init(from_runner: Match.Runner, to_runner: Match.Runner, at: Vector2) -> void:
		tagger = from_runner
		target = to_runner
		spot = at

var state := Match.new()
var stage := Stage.RULES
var court: Node2D
var root_ui: Control
var field: Control
var timer_label: Label
var feedback: Label
var controls: Control
var joystick: MovementController
var sprint_button: Button
var dodge_button: Button
var command_button: Button
var rescue_button: Button
var orders: Control
var dialog: Control
var paused_stage := Stage.LIVE
var countdown := 3.0
var feedback_time := 0.0
var tag_queue: Array[TagMoment] = []
var tag_elapsed := 0.0

func setup(names: Array[String], art: Array[SpriteFrames], show_rules := true) -> void:
	state.setup(names)
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	court.setup(state, art)
	state.notice.connect(_announce)
	state.runner_tagged.connect(_queue_tag)
	state.finished.connect(_match_finished)
	if show_rules:
		_rules()
	else:
		_start()

func _build_ui() -> void:
	root_ui = ColorRect.new()
	root_ui.color = Color("332b20")
	add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	root_ui.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 12
	layout.offset_right = -12
	layout.offset_top = 8
	layout.offset_bottom = -8
	layout.add_theme_constant_override("separation", 6)
	var header := HBoxContainer.new()
	layout.add_child(header)
	timer_label = MenuStyle.label("Blue 0  ·  05:00  ·  Red 0", 27)
	timer_label.add_theme_color_override("font_color", MenuStyle.PAPER)
	timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(timer_label)
	var pause_button := _button("Pause")
	pause_button.pressed.connect(_pause)
	header.add_child(pause_button)
	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.clip_contents = true
	layout.add_child(field)
	court = Court.new()
	field.add_child(court)
	field.resized.connect(_fit_court)
	_fit_court.call_deferred()

	feedback = MenuStyle.label("", 20)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.y = 48
	feedback.add_theme_color_override("font_color", MenuStyle.PAPER)
	layout.add_child(feedback)
	controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(controls)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(170, 170)
	controls.add_child(pad)
	joystick = JOYSTICK.instantiate()
	joystick.simulate_input_actions = false
	pad.add_child(joystick)
	joystick.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	joystick.position = Vector2(3, 3)
	joystick.scale = Vector2(0.78, 0.78)
	var actions := VBoxContainer.new()
	controls.add_child(actions)
	var skills := HBoxContainer.new()
	actions.add_child(skills)
	sprint_button = _button("Sprint [Shift]", RUN_ICON)
	dodge_button = _button("Roll [Space]", ROLL_ICON)
	sprint_button.pressed.connect(_sprint)
	dodge_button.pressed.connect(_dodge)
	skills.add_child(sprint_button)
	skills.add_child(dodge_button)
	command_button = _button("Orders [Q]", RALLY_ICON)
	command_button.pressed.connect(_toggle_orders)
	actions.add_child(command_button)

	orders = Control.new()
	orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(orders)
	orders.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	var fan := VBoxContainer.new()
	fan.alignment = BoxContainer.ALIGNMENT_CENTER
	fan.position = Vector2(-110, -340)
	orders.add_child(fan)
	var attack := _button("↑  Attack [1]", null, true)
	attack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	attack.pressed.connect(_order.bind(Match.Order.ATTACK))
	fan.add_child(attack)
	var lower := HBoxContainer.new()
	fan.add_child(lower)
	for entry in [["‹  Defend [2]", Match.Order.DEFEND], ["Rescue [3]  ›", Match.Order.RESCUE]]:
		var choice := _button(entry[0], null, true)
		choice.pressed.connect(_order.bind(entry[1]))
		if entry[1] == Match.Order.RESCUE: rescue_button = choice
		lower.add_child(choice)
	orders.hide()

func _button(title: String, icon: Texture2D = null, primary := false) -> Button:
	var button := MenuStyle.button(title, primary)
	button.custom_minimum_size = Vector2(96, 44)
	button.add_theme_font_size_override("font_size", 20)
	button.focus_mode = Control.FOCUS_NONE
	if icon:
		button.icon = icon
		button.add_theme_constant_override("icon_max_width", 22)
	for key in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := button.get_theme_stylebox(key).duplicate() as StyleBoxFlat
		box.content_margin_left = 9
		box.content_margin_right = 9
		button.add_theme_stylebox_override(key, box)
	return button

func _fit_court() -> void:
	var factor := maxf(0.001, minf(field.size.x / Court.SIZE.x, field.size.y / Court.SIZE.y))
	var normal_offset := (field.size - Court.SIZE * factor) * 0.5
	court.scale = Vector2.ONE * factor
	court.position = normal_offset
	if tag_queue.is_empty(): return

	var moment := tag_queue[0]
	var pan := smoothstep(TAG_HOLD, TAG_PAN_END, tag_elapsed)
	var hold := smoothstep(0.0, 0.16, tag_elapsed)
	var recover := smoothstep(TAG_LINE_HOLD, TAG_END, tag_elapsed)
	# Keep the tree and its waiting line in the same shot on short screens.
	var focus_zoom := clampf(field.size.y / (factor * 390.0), 1.18, 1.58)
	var zoom := lerpf(1.0, focus_zoom, hold * (1.0 - recover))
	var base: Vector2 = Match.BASES[moment.tagger.team]
	var arrival := Vector2(lerpf(moment.target.position.x, base.x, 0.4), base.y - 64.0)
	var focus := moment.spot.lerp(arrival, pan)
	var scaled_size := Court.SIZE * factor * zoom
	var center := field.size * 0.5 - focus * factor * zoom
	var bounds := field.size - scaled_size
	var zoom_offset := center.clamp(bounds.min(Vector2.ZERO), bounds.max(Vector2.ZERO))
	court.scale = Vector2.ONE * factor * zoom
	court.position = normal_offset.lerp(zoom_offset, hold * (1.0 - recover))

func _popup(title: String, body: String) -> VBoxContainer:
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	var shade := ColorRect.new()
	shade.color = Color("21170fbd")
	root_ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog = shade
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minf(490, root_ui.size.x - 62)
	column.add_theme_constant_override("separation", 9)
	panel.add_child(column)
	column.add_child(MenuStyle.label(title, 34))
	var description := MenuStyle.label(body, 21)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	return column

func _dialog_button(column: VBoxContainer, title: String, action: Callable, primary := false) -> void:
	var button := _button(title, null, primary)
	button.pressed.connect(action)
	column.add_child(button)

func _rules() -> void:
	var blue := "%s, %s, %s" % [state.runners[0].title, state.runners[1].title, state.runners[2].title]
	var red := "%s, %s, %s" % [state.runners[3].title, state.runners[4].title, state.runners[5].title]
	var column := _popup("Agawan Base", "6 players ready · 3 vs 3\nBlue: %s\nRed: %s\n\nTouch the Red tree to win. Whoever left their own tree most recently can tag. Look for TAG or DANGER below nearby rivals. Your own tree is safe. Rocks block movement and tags.\n\nCaught players wait beside the enemy tree. Touch a caught teammate to free them. Use Orders to Attack, Defend, or Rescue. Team Rally briefly speeds up Blue." % [blue, red])
	_dialog_button(column, "Start match", _start, true)
	_dialog_button(column, "Return to Barangay", _return)

func _start() -> void:
	if is_instance_valid(dialog): dialog.hide()
	stage = Stage.COUNTDOWN
	_show_countdown()

func _show_countdown() -> void:
	feedback.text = "Get ready… %d" % ceili(countdown)

func _physics_process(delta: float) -> void:
	if stage == Stage.TAG:
		_advance_tag(delta)
		return
	if stage == Stage.COUNTDOWN:
		countdown -= delta
		if countdown > 0.0:
			_show_countdown()
		else:
			stage = Stage.LIVE
			_announce("Go! Touch the Red tree.")
	if stage != Stage.LIVE: return
	if not tag_queue.is_empty():
		_begin_tag()
		return
	state.tick(delta, _movement())
	if not tag_queue.is_empty():
		_begin_tag()
		return
	if stage == Stage.RESULT: return
	court.refresh()
	rescue_button.disabled = not state.has_caught_runners(0)
	var seconds := ceili(state.time_left)
	timer_label.text = "Blue %d  ·  %02d:%02d  ·  Red %d" % [int(state.winner == 0), seconds / 60, seconds % 60, int(state.winner == 1)]
	var player: Match.Runner = state.runners[0]
	sprint_button.disabled = player.captured or player.sprint_cooldown > 0
	dodge_button.disabled = player.captured or player.roll_cooldown > 0
	sprint_button.text = "Sprint [Shift]" if player.sprint_cooldown <= 0 else "Sprint %ds" % ceili(player.sprint_cooldown)
	dodge_button.text = "Roll [Space]" if player.roll_cooldown <= 0 else "Roll %ds" % ceili(player.roll_cooldown)
	var order := String(Match.Order.keys()[state.order]).capitalize()
	command_button.text = "%s  ·  %s [Q]" % [order, "Rally %ds" % ceili(state.rally_cooldown) if state.rally_cooldown > 0.0 else "Rally ready"]
	feedback_time -= delta
	if feedback_time <= 0.0:
		if player.captured:
			feedback.text = "%s is coming to rescue you." % state.runners[state.rescue_runner].title if state.rescue_runner >= 0 else "Captured · Open Orders and select Rescue."
		elif state.has_caught_runners(0):
			feedback.text = "Touch a teammate marked CAUGHT to free them, or use Rescue."
		elif player.at_home:
			feedback.text = "Safe at the Blue tree · Leave to refresh your tag."
		else:
			feedback.text = "Touch the Red tree to win."

func _queue_tag(tagger: Match.Runner, target: Match.Runner, at: Vector2) -> void:
	tag_queue.append(TagMoment.new(tagger, target, at))
	court.tag_positions[target] = at

func _begin_tag() -> void:
	stage = Stage.TAG
	tag_elapsed = 0.0
	orders.hide()
	joystick.cancel_input()
	controls.hide()
	feedback.add_theme_font_size_override("font_size", 31)
	var moment := tag_queue[0]
	court.replay_target = moment.target
	court.replay_tagger = moment.tagger
	feedback.text = "%s tagged %s!" % [moment.tagger.title, moment.target.title]
	court.refresh(true)
	_fit_court()

func _advance_tag(delta: float) -> void:
	tag_elapsed += delta
	var moment := tag_queue[0]
	if tag_elapsed >= 0.54 and court.tag_positions.erase(moment.target):
		court.replay_tagger = null
		feedback.text = "%s is waiting by the %s tree." % [moment.target.title, Match.TEAM_NAMES[moment.tagger.team]]
		court.refresh(true)
	if tag_elapsed < TAG_END:
		_fit_court()
		return

	tag_queue.pop_front()
	if not tag_queue.is_empty():
		_begin_tag()
		return
	court.replay_target = null
	court.replay_tagger = null
	controls.show()
	feedback.add_theme_font_size_override("font_size", 20)
	court.refresh()
	_fit_court()
	stage = Stage.LIVE
	if state.winner != -2:
		_results(state.winner)
	else:
		_announce("Play on! Touch a caught teammate to free them.")

func _match_finished(winner: int) -> void:
	if tag_queue.is_empty(): _results(winner)

func _movement() -> Vector2:
	var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return joystick.movement_vector if not joystick.movement_vector.is_zero_approx() else keyboard

func _announce(message: String) -> void:
	feedback.text = message
	feedback_time = 2.7

func _sprint() -> void:
	if stage == Stage.LIVE: state.sprint()

func _dodge() -> void:
	if stage == Stage.LIVE: state.dodge(_movement())

func _toggle_orders() -> void:
	if stage == Stage.LIVE: orders.visible = not orders.visible

func _order(command: Match.Order) -> void:
	if stage != Stage.LIVE: return
	orders.hide()
	state.command(command)

func _pause() -> void:
	if stage == Stage.PAUSED:
		dialog.hide()
		stage = paused_stage
		return
	if stage not in [Stage.LIVE, Stage.COUNTDOWN, Stage.TAG]: return
	paused_stage = stage
	stage = Stage.PAUSED
	orders.hide()
	joystick.cancel_input()
	var column := _popup("Sandali muna", "The Agawan Base clock is paused.")
	_dialog_button(column, "Resume", _pause, true)
	_dialog_button(column, "Return to Barangay", _return)

func _results(winner: int) -> void:
	stage = Stage.RESULT
	orders.hide()
	var rewards := {"cooperation": 10 if state.rescues > 0 or winner == 0 else 0, "respect": 5}
	completed.emit(rewards)
	var title := "Draw" if winner < 0 else "%s team wins!" % Match.TEAM_NAMES[winner]
	var column := _popup(title, "Blue %d · Red %d\nTags: Blue %d · Red %d\nBlue rescues: %d\n\nGMRC · Cooperation +%d · Respect +%d" % [int(winner == 0), int(winner == 1), state.tags[0], state.tags[1], state.rescues, rewards.cooperation, rewards.respect])
	_dialog_button(column, "Return to Barangay", _return, true)

func _return() -> void:
	hide()
	returned.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.physical_keycode:
		KEY_ESCAPE: _pause()
		KEY_SHIFT: _sprint()
		KEY_SPACE: _dodge()
		KEY_Q: _toggle_orders()
		KEY_1: _order(Match.Order.ATTACK)
		KEY_2: _order(Match.Order.DEFEND)
		KEY_3: _order(Match.Order.RESCUE)
		_: return
	root_ui.get_viewport().set_input_as_handled()
