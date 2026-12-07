extends RefCounted

static func visible_ground(court: Node2D, viewport_size: Vector2) -> Rect2:
	var tile := Vector2(128, 64)
	var origin := ((-court.position / court.scale) / tile).floor() * tile
	var end := (((viewport_size - court.position) / court.scale) / tile).ceil() * tile
	return Rect2(origin, end - origin)

static func draw(canvas: CanvasItem, texture: Texture2D, bounds: Rect2, tile_size: Vector2, tint: Color) -> void:
	# Stagger neighboring diamonds by half their height.
	var texture_scale := texture.get_size() / tile_size
	for row in range(-1, ceili(bounds.size.y / (tile_size.y * 0.5))):
		for col in range(-1, ceili(bounds.size.x / tile_size.x) + 1):
			var offset := Vector2((col + posmod(row, 2) * 0.5) * tile_size.x, row * tile_size.y * 0.5)
			var tile := Rect2(bounds.position + offset, tile_size)
			var clipped := tile.intersection(bounds)
			if not clipped.has_area(): continue
			var source := Rect2((clipped.position - tile.position) * texture_scale, clipped.size * texture_scale)
			canvas.draw_texture_rect_region(texture, clipped, source, tint)
