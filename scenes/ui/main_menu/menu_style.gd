class_name MenuStyle
extends RefCounted
const INK := Color("513321")
const PAPER := Color("f4e9d5")
const FONT = preload("res://assets/fonts/PatrickHand-Regular.ttf")
static func panel(fill := Color("ecd6ae")) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = Color("835737")
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box
static func button(text: String, primary := false) -> Button:
	var control := Button.new()
	control.text = text
	control.custom_minimum_size = Vector2(250,54)
	control.add_theme_font_override("font",FONT)
	control.add_theme_font_size_override("font_size",25)
	for state in ["normal","hover","pressed","focus","disabled"]:
		control.add_theme_stylebox_override(state,panel(Color("d5a25c") if state == "hover" or state == "focus" else (Color("8a4b2b") if primary else Color("ecd6ae"))))
	control.add_theme_color_override("font_color",Color("fff2d8") if primary else INK)
	control.add_theme_color_override("font_hover_color",INK)
	control.add_theme_color_override("font_focus_color",INK)
	control.add_theme_color_override("font_disabled_color",Color("9d8971"))
	return control
static func label(text: String, size := 20) -> Label:
	var control := Label.new()
	control.text = text
	control.add_theme_font_override("font",FONT)
	control.add_theme_font_size_override("font_size",size)
	control.add_theme_color_override("font_color",INK)
	return control
