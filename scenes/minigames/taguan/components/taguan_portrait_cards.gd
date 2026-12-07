class_name TaguanPortraitCards
extends RefCounted

static var faces: Dictionary = {}

static func paper() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("eed8b3")
	style.border_color = Color("805334")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(4)
	return style

## Crop the head from the existing idle art; no new character drawing is needed.
static func face(texture: Texture2D) -> AtlasTexture:
	if faces.has(texture): return faces[texture]
	var bounds := texture.get_image().get_used_rect()
	var crop := AtlasTexture.new()
	crop.atlas = texture
	crop.region = Rect2(bounds.position, Vector2(bounds.size.x, roundf(bounds.size.y * 0.59)))
	crop.filter_clip = true
	faces[texture] = crop
	return crop

static func populate(panel: PanelContainer, actors: Array[Node2D], numbered := false) -> Array[Control]:
	var cards: Array[Control] = []
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	for actor in actors:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(64,80)
		card.add_theme_stylebox_override("panel",paper())
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(card)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation",0)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(column)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(56,52)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sprite := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if sprite != null: portrait.texture = face(sprite.sprite_frames.get_frame_texture("south_idle",0))
		column.add_child(portrait)
		var label := Label.new()
		var title := MaibaTayaLogic._get_name(actor)
		label.text = "%d  %s" % [cards.size() + 1, title] if numbered else title
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",preload("res://assets/fonts/PatrickHand-Regular.ttf"))
		label.add_theme_font_size_override("font_size",16)
		label.add_theme_color_override("font_color",Color("513726"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
		cards.append(card)
	return cards
