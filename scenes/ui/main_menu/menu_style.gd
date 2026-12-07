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

static func overlay_label(parent: Control, caption: String, font_size: int, bottom: bool, top_offset: float) -> Label:
	var caption_label := label(caption, font_size)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_label.add_theme_color_override("font_color", PAPER)
	caption_label.add_theme_color_override("font_outline_color", Color("30251c"))
	caption_label.add_theme_constant_override("outline_size", 6)
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(caption_label)
	caption_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	caption_label.offset_left = 12
	caption_label.offset_right = -12
	caption_label.offset_top = top_offset
	caption_label.offset_bottom = top_offset + font_size + 6
	return caption_label

static func action_button(parent: Node, caption: String, callback: Callable, primary := false) -> Button:
	var control := button(caption, primary)
	control.custom_minimum_size = Vector2(0, 42)
	control.add_theme_font_size_override("font_size", 19)
	control.focus_mode = Control.FOCUS_NONE
	control.pressed.connect(callback)
	parent.add_child(control)
	return control

static func court_action_bar(parent: Control, bottom := true) -> HBoxContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	center.offset_top = -62 if bottom else 48
	center.offset_bottom = -10 if bottom else 100
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	center.add_child(row)
	return row
