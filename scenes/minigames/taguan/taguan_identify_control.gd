class_name TaguanIdentifyControl
extends Control

var coordinator: TaguanMatchCoordinator
var action: Button
var popup: PanelContainer
var cards: Array[Control] = []
var choices: Array[Node2D] = []
var target: Node2D
var pointer := -2 # -2 inactive, -1 mouse, otherwise touch index
var hovered := -1

func _ready() -> void:
	coordinator = get_parent().get_parent()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	action = Button.new()
	action.text = "Kilalanin\nHold + drag"
	action.custom_minimum_size = Vector2(140,64)
	action.add_theme_font_override("font",preload("res://assets/fonts/PatrickHand-Regular.ttf"))
	action.add_theme_font_size_override("font_size",20)
	action.add_theme_color_override("font_color",Color("513726"))
	action.add_theme_color_override("font_hover_color",Color("513726"))
	for state in ["normal","hover","pressed","disabled"]: action.add_theme_stylebox_override(state,TaguanPortraitCards.paper())
	action.gui_input.connect(_on_action_input)
	add_child(action)
	popup = PanelContainer.new()
	popup.add_theme_stylebox_override("panel",TaguanPortraitCards.paper())
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(popup)
	popup.hide()

func _process(_delta: float) -> void:
	visible = coordinator.identification.available()
	if not visible:
		cancel()
		return
	var screen := get_viewport_rect().size
	action.position = Vector2(maxf(16,screen.x-390),screen.y-100)
	action.size = Vector2(140,64)
	popup.position = Vector2(maxf(12,screen.x-popup.size.x-24),maxf(12,screen.y-popup.size.y-245))
	action.disabled = pointer == -2 and coordinator.identification.aimed_target() == null
	action.modulate.a = 0.5 if action.disabled else 1.0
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
	hovered = -1
	choices.clear()
	for actor in coordinator.hiders:
		if coordinator.identification.unresolved(actor): choices.append(actor)
	for child in popup.get_children():
		popup.remove_child(child)
		child.queue_free()
	cards = TaguanPortraitCards.populate(popup,choices)
	popup.reset_size()
	popup.show()

func _input(event: InputEvent) -> void:
	if pointer == -2: return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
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
	pointer = -2
	target = null
	hovered = -1
	if popup != null: popup.hide()
	if action != null: action.set_pressed_no_signal(false)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: cancel()
