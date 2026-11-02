class_name TaguanPortraitCards
extends RefCounted

static func paper() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("eed8b3")
	style.border_color = Color("805334")
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

static func populate(panel: PanelContainer, actors: Array[Node2D]) -> Array[Control]:
	var cards: Array[Control] = []
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var hint := Label.new()
	hint.text = "Sino iyon? Release on a portrait · Outside to cancel"
	hint.add_theme_font_override("font",preload("res://assets/fonts/PatrickHand-Regular.ttf"))
	hint.add_theme_font_size_override("font_size",18)
	hint.add_theme_color_override("font_color",Color("513726"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(hint)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	for actor in actors:
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(86,116)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(card)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(86,88)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sprite := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if sprite != null: portrait.texture = sprite.sprite_frames.get_frame_texture("south_idle",0)
		card.add_child(portrait)
		var label := Label.new()
		label.text = MaibaTayaLogic._get_name(actor)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",preload("res://assets/fonts/PatrickHand-Regular.ttf"))
		label.add_theme_color_override("font_color",Color("513726"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(label)
		cards.append(card)
	return cards
