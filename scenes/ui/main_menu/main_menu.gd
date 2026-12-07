extends Control

var column: VBoxContainer
var heading: Label
var continue_button: Button
var start_button: Button
var settings_layer: ColorRect
var replace_dialog: ConfirmationDialog
var launch_error: AcceptDialog
var music: AudioStreamPlayer

func _ready() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	var paper := ColorRect.new()
	paper.color = MenuStyle.PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)
	heading = MenuStyle.label("Kaidto",88)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	start_button = MenuStyle.button("Start Game",true)
	start_button.pressed.connect(_start)
	column.add_child(start_button)
	continue_button = MenuStyle.button("Continue")
	continue_button.disabled = not GameSession.has_save()
	continue_button.pressed.connect(func(): _launch(true))
	column.add_child(continue_button)
	var settings := MenuStyle.button("Settings")
	settings.pressed.connect(_open_settings)
	column.add_child(settings)
	var quit := MenuStyle.button("Quit")
	quit.disabled = OS.has_feature("web")
	quit.tooltip_text = "Close the browser tab to quit." if quit.disabled else ""
	quit.pressed.connect(func(): get_tree().quit())
	column.add_child(quit)
	replace_dialog = ConfirmationDialog.new()
	replace_dialog.title = "Start a new visit?"
	replace_dialog.dialog_text = "This replaces your saved barrio visit and round history."
	replace_dialog.confirmed.connect(func(): _launch(false))
	add_child(replace_dialog)
	launch_error = AcceptDialog.new()
	launch_error.title = "Could not open the barrio"
	add_child(launch_error)
	GameSession.launch_failed.connect(_on_launch_failed)
	music = AudioStreamPlayer.new()
	var stream := preload("res://assets/audio/music/harana_at_daybreak.mp3").duplicate() as AudioStreamMP3
	stream.loop = true
	music.stream = stream
	music.bus = "Music"
	music.volume_db = -20
	add_child(music)
	music.play()
	resized.connect(_layout)
	_layout()
	if continue_button.disabled: start_button.grab_focus()
	else: continue_button.grab_focus()

func _layout() -> void:
	var portrait := size.y > size.x
	var compact := size.y < 400
	var small := portrait or size.y < 620
	column.custom_minimum_size.x = 270 if portrait else 250
	heading.add_theme_font_size_override("font_size", 38 if compact else (54 if small else 88))
	column.add_theme_constant_override("separation", 4 if compact else (6 if small else 10))

func _start() -> void:
	if GameSession.has_save(): replace_dialog.popup_centered(Vector2i(420,160))
	else: _launch(false)

func _launch(resume: bool) -> void:
	start_button.disabled = true
	continue_button.disabled = true
	GameSession.enter_world(resume)

func _on_launch_failed(message: String) -> void:
	start_button.disabled = false
	continue_button.disabled = not GameSession.has_save()
	launch_error.dialog_text = message
	launch_error.popup_centered(Vector2i(420, 160))

func _open_settings() -> void:
	if is_instance_valid(settings_layer): return
	for control in column.get_children():
		if control is BaseButton: control.focus_mode = Control.FOCUS_NONE
	settings_layer = ColorRect.new()
	settings_layer.color = Color(0.16,0.10,0.04,0.55)
	settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(settings_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_layer.add_child(center)
	var settings := MenuSettings.new()
	center.add_child(settings)
	settings.closed.connect(_close_settings)
	settings.find_children("*","HSlider",true,false)[0].grab_focus()

func _close_settings() -> void:
	if is_instance_valid(settings_layer): settings_layer.queue_free()
	settings_layer = null
	for control in column.get_children():
		if control is BaseButton: control.focus_mode = Control.FOCUS_ALL
	start_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_instance_valid(settings_layer):
		_close_settings()
		get_viewport().set_input_as_handled()
