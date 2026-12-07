extends CanvasLayer

signal returned(ended: bool)
signal completed(rewards: Dictionary)

const Match = preload("res://scenes/minigames/agawan/agawan_match.gd")
const Court = preload("res://scenes/minigames/agawan/agawan_court.gd")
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
var roster: Array[String] = []
var stage := Stage.RULES
var court: Node2D
var root_ui: Control
var field: Control
var timer_label: Label
var feedback: Label
var shortcuts: HBoxContainer
var orders: HBoxContainer
var sprint_button: Button
var roll_button: Button
var orders_button: Button
var rescue_button: Button
var dialog: Control
var paused_stage := Stage.LIVE
var countdown := 3.0
var feedback_time := 0.0
var tag_queue: Array[TagMoment] = []
var tag_elapsed := 0.0

func setup(names: Array[String], art: Array[SpriteFrames], show_rules := true) -> void:
	roster = names.duplicate()
	state.setup(roster)
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	court.setup(state, art)
	_connect_match()
	if show_rules:
		_rules()
	else:
		_start()

func _connect_match() -> void:
	state.notice.connect(_announce)
	state.runner_tagged.connect(_queue_tag)
	state.finished.connect(_match_finished)

func _build_ui() -> void:
	root_ui = ColorRect.new()
	root_ui.color = Color("332b20")
	add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field = Control.new()
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.clip_contents = true
	root_ui.add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	court = Court.new()
	field.add_child(court)
	field.resized.connect(_fit_court)
	_fit_court.call_deferred()

	timer_label = MenuStyle.overlay_label(root_ui, "05:00", 26, false, 12)
	shortcuts = MenuStyle.court_action_bar(root_ui)
	sprint_button = MenuStyle.action_button(shortcuts, "Sprint [Shift]", _sprint)
	roll_button = MenuStyle.action_button(shortcuts, "Roll [Space]", _dodge)
	orders_button = MenuStyle.action_button(shortcuts, "Orders [Q]", _toggle_orders)
	MenuStyle.action_button(shortcuts, "Pause [Esc]", _pause)
	feedback = MenuStyle.overlay_label(root_ui, "", 22, true, -94)
	orders = MenuStyle.court_action_bar(root_ui, false)
	MenuStyle.action_button(orders, "Attack [1]", _order.bind(Match.Order.ATTACK))
	MenuStyle.action_button(orders, "Defend [2]", _order.bind(Match.Order.DEFEND))
	rescue_button = MenuStyle.action_button(orders, "Rescue [3]", _order.bind(Match.Order.RESCUE))
	rescue_button.disabled = true
	orders.hide()

func _fit_court() -> void:
	if not is_instance_valid(court): return
	var factor := maxf(0.001, minf(field.size.x / Court.SIZE.x, field.size.y / Court.SIZE.y))
	var normal_offset := (field.size - Court.SIZE * factor) * 0.5
	court.scale = Vector2.ONE * factor
	court.position = normal_offset
	if tag_queue.is_empty():
		court.fit_ground(field.size)
		return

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
	court.fit_ground(field.size)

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

func _rules() -> void:
	var column := _popup("Agawan Base", "Touch the opposing tree to win. Whoever left their own tree most recently can tag. Your tree is safe.\n\nTouch a teammate marked with an X to free them.")
	MenuStyle.action_button(column, "Start match [Enter]", _start, true)
	MenuStyle.action_button(column, "Return to Barangay [Esc]", _return)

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
			_announce("Go!")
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
	var seconds := ceili(state.time_left)
	timer_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	var player: Match.Runner = state.runners[0]
	sprint_button.text = "Sprint %ds" % ceili(player.sprint_cooldown) if player.sprint_cooldown > 0.0 else "Sprint [Shift]"
	roll_button.text = "Roll %ds" % ceili(player.roll_cooldown) if player.roll_cooldown > 0.0 else "Roll [Space]"
	sprint_button.disabled = player.captured or player.sprint_cooldown > 0.0
	roll_button.disabled = player.captured or player.roll_cooldown > 0.0
	var order := String(Match.Order.keys()[state.order]).capitalize()
	orders_button.text = "%s · Orders [Q]" % order
	rescue_button.disabled = not state.has_caught_runners(0)
	feedback_time -= delta
	if feedback_time <= 0.0:
		if player.captured:
			feedback.text = "%s is coming to rescue you." % state.runners[state.rescue_runner].title if state.rescue_runner >= 0 else "Captured · Open Orders and select Rescue."
		elif state.has_caught_runners(0):
			feedback.text = "Touch a teammate marked with an X to free them, or use Rescue."
		else:
			feedback.text = ""

func _queue_tag(tagger: Match.Runner, target: Match.Runner, at: Vector2) -> void:
	tag_queue.append(TagMoment.new(tagger, target, at))
	court.tag_positions[target] = at

func _tag_caption(tagger: Match.Runner, target: Match.Runner) -> String:
	if target == state.runners[0]: return "Tagged by %s" % tagger.title
	return "%s tagged %s" % [tagger.title, target.title]

func _begin_tag() -> void:
	stage = Stage.TAG
	tag_elapsed = 0.0
	orders.hide()
	shortcuts.hide()
	feedback.add_theme_font_size_override("font_size", 31)
	var moment := tag_queue[0]
	court.replay_target = moment.target
	court.replay_tagger = moment.tagger
	feedback.text = _tag_caption(moment.tagger, moment.target)
	court.refresh(true)
	_fit_court()

func _advance_tag(delta: float) -> void:
	tag_elapsed += delta
	var moment := tag_queue[0]
	if tag_elapsed >= 0.54 and court.tag_positions.erase(moment.target):
		court.replay_tagger = null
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
	shortcuts.show()
	feedback.add_theme_font_size_override("font_size", 20)
	court.refresh()
	_fit_court()
	stage = Stage.LIVE
	if state.winner != -2:
		_results(state.winner)
	else:
		feedback.text = ""
		feedback_time = 0.0

func _match_finished(winner: int) -> void:
	if tag_queue.is_empty(): _results(winner)

func _movement() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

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
	var column := _popup("Sandali muna", "The Agawan Base clock is paused.")
	MenuStyle.action_button(column, "Resume [Enter / Esc]", _pause, true)
	MenuStyle.action_button(column, "Return to Barangay [R]", _return)

func _results(winner: int) -> void:
	stage = Stage.RESULT
	orders.hide()
	var rewards := {"cooperation": 10 if state.rescues > 0 or winner == 0 else 0, "respect": 5}
	completed.emit(rewards)
	var title := "Draw" if winner < 0 else ("Your team wins!" if winner == 0 else "Your team lost")
	var column := _popup(title, "Team tags: %d · Rescues: %d\n\nGMRC · Cooperation +%d · Respect +%d" % [state.tags[0], state.rescues, rewards.cooperation, rewards.respect])
	MenuStyle.action_button(column, "Keep playing [F]", _replay, true)
	MenuStyle.action_button(column, "End game [Enter / Esc]", _return)

func _replay() -> void:
	if stage != Stage.RESULT: return
	state = Match.new()
	state.setup(roster)
	_connect_match()
	court.match_state = state
	court.refresh()
	rescue_button.disabled = true
	timer_label.text = "05:00"
	countdown = 3.0
	_start()

func _return() -> void:
	hide()
	returned.emit(stage == Stage.RESULT)
	queue_free()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if stage == Stage.RULES:
		match key:
			KEY_ENTER, KEY_KP_ENTER: _start()
			KEY_ESCAPE: _return()
			_: return
	elif stage == Stage.PAUSED:
		match key:
			KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE: _pause()
			KEY_R: _return()
			_: return
	elif stage == Stage.RESULT:
		match key:
			KEY_F: _replay()
			KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE: _return()
			_: return
	else:
		match key:
			KEY_ESCAPE: _pause()
			KEY_SHIFT: _sprint()
			KEY_SPACE: _dodge()
			KEY_Q: _toggle_orders()
			KEY_1: _order(Match.Order.ATTACK)
			KEY_2: _order(Match.Order.DEFEND)
			KEY_3: _order(Match.Order.RESCUE)
			_: return
	get_viewport().set_input_as_handled()
