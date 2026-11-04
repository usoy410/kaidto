class_name MenuSettings
extends PanelContainer
signal closed
var values := {}
var message: Label
func _ready() -> void:
	add_theme_stylebox_override("panel",MenuStyle.panel())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380,minf(620,get_viewport_rect().size.y-64))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",7)
	scroll.add_child(column)
	column.add_child(MenuStyle.label("Settings",30))
	values = GamePreferences.load_values()
	for entry in [["Master volume","master"],["Music volume","music"]]:
		column.add_child(MenuStyle.label(entry[0]))
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.value = values[entry[1]] * 100
		slider.custom_minimum_size = Vector2(320,36)
		slider.value_changed.connect(func(value: float):
			values[entry[1]] = value / 100.0
			_save())
		column.add_child(slider)
	column.add_child(MenuStyle.label("Graphics · world resolution",20))
	var graphics := OptionButton.new()
	graphics.custom_minimum_size = Vector2(320,42)
	graphics.add_theme_font_size_override("font_size",22)
	for state in ["normal","hover","pressed","focus"]: graphics.add_theme_stylebox_override(state,MenuStyle.panel())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: graphics.add_theme_color_override(state,MenuStyle.INK)
	for i in 3: graphics.add_item("%s · %d%%" % [GraphicsProfile.NAMES[i],roundi(GraphicsProfile.SCALES[i]*100)])
	graphics.select(values.graphics)
	graphics.item_selected.connect(func(index: int):
		values.graphics = index
		_save())
	column.add_child(graphics)
	for entry in [["Fullscreen","fullscreen"],["Gentle effects","gentle"]]:
		var toggle := CheckButton.new()
		toggle.text = entry[0]
		toggle.button_pressed = values[entry[1]]
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]: toggle.add_theme_color_override(state,MenuStyle.INK)
		toggle.add_theme_font_size_override("font_size",23)
		toggle.disabled = entry[1] == "fullscreen" and OS.has_feature("web")
		toggle.toggled.connect(func(enabled: bool):
			values[entry[1]] = enabled
			_save())
		column.add_child(toggle)
	column.add_child(MenuStyle.label("Gentle effects reduces scenery motion and shadows.",16))
	message = MenuStyle.label("Changes are saved automatically.",17)
	column.add_child(message)
	if OS.is_debug_build():
		var probe := MenuStyle.button("Flashlight graphics test")
		probe.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/diagnostics/flashlight_probe.tscn"))
		column.add_child(probe)
	var back := MenuStyle.button("Back")
	back.pressed.connect(func(): closed.emit())
	column.add_child(back)
func _save() -> void:
	message.text = "Changes saved." if GamePreferences.apply(values) == OK else "Could not save settings. Please try again."
