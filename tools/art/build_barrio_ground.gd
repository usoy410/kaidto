extends SceneTree

## Builds the small native TileMapLayer used by the barrio, with editable cells.
## Run with Godot --headless --path . -s tools/art/build_barrio_ground.gd.
func _init() -> void:
	var ground := TileMapLayer.new()
	ground.name = "isometric_base"
	ground.z_index = -1
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(256, 128)
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	for index in 2:
		var source := TileSetAtlasSource.new()
		var kind := "grass" if index == 0 else "dirt"
		source.texture = load("res://assets/sprites/environment/crayon/terrain/" + kind + "_v001.png")
		source.texture_region_size = Vector2i(256, 128)
		source.create_tile(Vector2i.ZERO)
		tiles.add_source(source, index)
	ground.tile_set = tiles
	for column in range(-5, 6):
		for row in range(-5, 6):
			var dirt := absi(column) <= 1 or row == 1 or (row == -1 and absi(column) <= 3)
			ground.set_cell(Vector2i(column, row), 1 if dirt else 0, Vector2i.ZERO)
	# Give every house a dirt landing without moving its physical entry point.
	for entry in [Vector2(-519.36, 193.76), Vector2(405.12, 200), Vector2(-197.76, -122), Vector2(460.64, -160), Vector2(-494.88, -110)]:
		ground.set_cell(ground.local_to_map(entry), 1, Vector2i.ZERO)
	# A flat matching underlay prevents tiny crayon-edge alpha gaps exposing sky.
	var corners := PackedVector2Array()
	for cell in ground.get_used_cells():
		var center := ground.map_to_local(cell)
		for offset in [Vector2(-128, 0), Vector2(128, 0), Vector2(0, -64), Vector2(0, 64)]:
			corners.append(center + offset)
	var underlay := Polygon2D.new()
	underlay.name = "GroundUnderlay"
	underlay.polygon = Geometry2D.convex_hull(corners)
	underlay.color = Color("a6af54")
	underlay.z_index = -1
	ground.add_child(underlay)
	underlay.owner = ground
	var scene := PackedScene.new()
	assert(scene.pack(ground) == OK)
	assert(ResourceSaver.save(scene, "res://scenes/world/barrio_map/crayon_ground.tscn") == OK)
	print("Ground cells: ", ground.get_used_cells().size(), "; outline: ", underlay.polygon)
	ground.free()
	quit()
