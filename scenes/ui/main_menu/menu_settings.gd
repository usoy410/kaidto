class_name MenuSettings
extends PanelContainer
signal closed
var values := {}
var message: Label
func _ready() -> void:
	add_theme_stylebox_override("panel",MenuStyle.panel())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	add_child(column)
	column.add_child(MenuStyle.label("Settings",38))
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
	column.add_child(MenuStyle.label("Gentle effects reduces moving scenery and shadows.",17))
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
