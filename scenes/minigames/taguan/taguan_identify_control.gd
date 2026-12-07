class_name TaguanIdentifyControl
extends Control

const KEYBOARD := -3

var coordinator: TaguanMatchCoordinator
var action: ActionButton
var shortcut: Label
var popup: PanelContainer
var cards: Array[Control] = []
var choices: Array[Node2D] = []
var target: Node2D
var pointer := -2 # -2 inactive, -1 mouse, otherwise touch index
var hovered := -1

func _ready() -> void:
	coordinator = get_parent().get_parent()
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	action = CrayonHUDButton.create(preload("res://assets/ui/crayon/identify_button_v001.png"),76,"K")
	action.tooltip_text = "Hold and drag to a portrait, or press K to identify"
	action.gui_input.connect(_on_action_input)
	add_child(action)
	shortcut = MenuStyle.label("K  Identify", 20)
	shortcut.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shortcut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortcut.add_theme_color_override("font_color", MenuStyle.PAPER)
	shortcut.add_theme_color_override("font_outline_color", Color("30251c"))
	shortcut.add_theme_constant_override("outline_size", 6)
	add_child(shortcut)
	popup = PanelContainer.new()
	popup.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(popup)
	popup.hide()

func _process(_delta: float) -> void:
	visible = coordinator.identification.available()
	if not visible:
		cancel()
		return
	var screen := get_viewport_rect().size
	action.position = Vector2(maxf(16,screen.x-318),screen.y-126)
	action.size = Vector2(76,76)
	action.disabled = pointer == -2 and coordinator.identification.aimed_target() == null
	action.modulate.a = 0.5 if action.disabled else 1.0
	shortcut.size.x = screen.x
	shortcut.position.y = screen.y - 56
	shortcut.visible = pointer == KEYBOARD or (not action.visible and not action.disabled)
	shortcut.text = "1–%d  Choose a portrait    ·    Esc  Cancel" % choices.size() if pointer == KEYBOARD else "K  Identify"
	var popup_center := screen.x * 0.5 if pointer == KEYBOARD else action.position.x + 38
	popup.position = Vector2(clampf(popup_center - popup.size.x * 0.5, 12, maxf(12, screen.x - popup.size.x - 12)), maxf(12, screen.y - popup.size.y - (66 if pointer == KEYBOARD else 245)))
	if pointer != -2 and (not coordinator.identification.unresolved(target) or not coordinator._seeker_can_see(target)):
		cancel()
	queue_redraw()

func _draw() -> void:
	var marked := target if pointer != -2 else coordinator.identification.aimed_target()
	if is_instance_valid(marked) and visible:
		var point := marked.get_global_transform_with_canvas().origin
		draw_arc(point,23,0,TAU,32,Color("f4d277"),2.0,true)

func _on_action_input(event: InputEvent) -> void:
	if action.disabled or pointer != -2: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		begin(-1)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		begin(event.index)
		accept_event()

func begin(pointer_id: int) -> void:
	target = coordinator.identification.aimed_target()
	if target == null: return
	pointer = pointer_id
	action.is_active = true
	action._on_button_down()
	hovered = -1
	choices.clear()
	for actor in coordinator.hiders:
		if coordinator.identification.unresolved(actor): choices.append(actor)
	for child in popup.get_children():
		popup.remove_child(child)
		child.queue_free()
	cards = TaguanPortraitCards.populate(popup, choices, pointer_id == KEYBOARD)
	popup.reset_size()
	popup.show()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_K and pointer == -2 and coordinator.identification.available():
			begin(KEYBOARD)
			if pointer == KEYBOARD: _consume_key()
			return
		if pointer == KEYBOARD and key >= KEY_1 and key < KEY_1 + choices.size():
			coordinator.identification.submit(target, choices[key - KEY_1])
			cancel()
			_consume_key()
			return
		if pointer != -2 and key == KEY_ESCAPE:
			cancel()
			_consume_key()
		return
	if pointer == -2: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		get_viewport().set_input_as_handled()
	elif pointer == -1 and event is InputEventMouseMotion:
		track(event.position)
		get_viewport().set_input_as_handled()
	elif pointer == -1 and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		release_at(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == pointer:
		track(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.index == pointer and not event.pressed:
		if event.canceled: cancel()
		else: release_at(event.position)
		get_viewport().set_input_as_handled()

func _consume_key() -> void:
	# The world can receive input through a SubViewport while pause listens on the window.
	get_viewport().set_input_as_handled()
	get_window().set_input_as_handled()

func track(at: Vector2) -> void:
	hovered = -1
	for i in cards.size():
		var over := cards[i].get_global_rect().has_point(at)
		cards[i].modulate = Color("f4d277") if over else Color.WHITE
		if over: hovered = i

func release_at(at: Vector2) -> void:
	track(at)
	if hovered >= 0: coordinator.identification.submit(target,choices[hovered])
	cancel()

func cancel() -> void:
	var was_dragging := pointer != -2
	pointer = -2
	target = null
	hovered = -1
	if popup != null: popup.hide()
	if action != null:
		action.set_pressed_no_signal(false)
		if was_dragging:
			action.is_active = false
			action._on_button_up()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: cancel()
