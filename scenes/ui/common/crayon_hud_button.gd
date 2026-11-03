class_name CrayonHUDButton
extends RefCounted

## Shares the existing action-button feedback and handwritten hint treatment.
static func create(texture: Texture2D, extent := 76.0, hint := "") -> ActionButton:
	var button := ActionButton.new()
	button.texture_normal = texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2(extent,extent)
	button.size = Vector2(extent,extent)
	button.pivot_offset = button.size * 0.5
	if not hint.is_empty():
		var label := Label.new()
		label.text = hint
		label.position = Vector2(-16,extent-2)
		label.size.x = extent+32
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font",preload("res://assets/fonts/PatrickHand-Regular.ttf"))
		label.add_theme_font_size_override("font_size",14)
		label.add_theme_color_override("font_color",Color("f5dfad"))
		label.add_theme_color_override("font_outline_color",Color("382219"))
		label.add_theme_constant_override("outline_size",4)
		button.add_child(label)
	return button
