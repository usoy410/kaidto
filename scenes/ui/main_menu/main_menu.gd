extends Control

var artwork: TextureRect
var column: VBoxContainer
var heading: Label
var note: Label
var continue_button: Button
var start_button: Button
var settings_layer: ColorRect
var replace_dialog: ConfirmationDialog
var music: AudioStreamPlayer

func _ready() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	var paper := ColorRect.new()
	paper.color = MenuStyle.PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	artwork = TextureRect.new()
	artwork.texture = preload("res://assets/ui/crayon/menu/running_barkada_v001.png")
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	add_child(column)
	column.add_child(MenuStyle.label("MGA LARO NG ATING KABATAAN",16))
	heading = MenuStyle.label("Kaidto",88)
	column.add_child(heading)
	column.add_child(MenuStyle.label("Takbo. Tago. Tawanan.\nBalik tayo sa barrio.",21))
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
	note = MenuStyle.label("",17)
	note.custom_minimum_size.x = 250
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	_refresh_note()
	replace_dialog = ConfirmationDialog.new()
	replace_dialog.title = "Start a new visit?"
	replace_dialog.dialog_text = "This replaces your saved barrio visit and round history."
	replace_dialog.confirmed.connect(func(): _launch(false))
	add_child(replace_dialog)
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
	artwork.position = Vector2.ZERO
	artwork.size = Vector2(size.x,minf(size.x*2.0/3.0,maxf(0,size.y-490))) if portrait else size
	column.size.x = 270 if portrait else 250
	column.position = Vector2((size.x-column.size.x)/2.0, artwork.size.y+8) if portrait else Vector2(maxf(28,(size.x-size.y*1.5)/2.0+32),maxf(20,size.y*0.065))
	heading.add_theme_font_size_override("font_size",54 if portrait or size.y < 620 else 88)
	column.add_theme_constant_override("separation",6 if portrait or size.y < 620 else 10)
	column.set_deferred("size",Vector2(column.size.x,0))

func _refresh_note() -> void:
	var data := WorldCheckpoint.read(GameSession.save_path)
	if data.is_empty():
		note.text = "Your next childhood memory starts here."
		continue_button.tooltip_text = "Start a game to create your first save."
	else:
		note.text = "Saved visit · Day %d" % data.day
		if not data.match.is_empty() and not bool(data.match.get("over",false)):
			note.text += "\nContinue restarts this round from counting."

func _start() -> void:
	if GameSession.has_save(): replace_dialog.popup_centered(Vector2i(420,160))
	else: _launch(false)

func _launch(resume: bool) -> void:
	start_button.disabled = true
	continue_button.disabled = true
	note.text = "Pabalik sa barrio…"
	GameSession.enter_world(resume)

func _on_launch_failed(message: String) -> void:
	note.text = message
	start_button.disabled = false
	continue_button.disabled = not GameSession.has_save()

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
