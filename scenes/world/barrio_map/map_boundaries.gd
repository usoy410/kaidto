extends StaticBody2D

## Builds world collisions only on exposed edges of the painted isometric ground.
## Shared tile edges stay open so characters can cross the barrio freely.

## Ground layer whose diamond footprints define the playable area.
@export var terrain_path: NodePath = NodePath("../isometric_base")


func _ready() -> void:
	collision_layer = 1 # World geometry; both the player and playmates collide with it.
	collision_mask = 0
	var terrain := get_node(terrain_path) as TileMapLayer
	assert(terrain != null and terrain.tile_set != null, "Map boundaries require terrain")
	assert(terrain.tile_set.tile_shape == TileSet.TILE_SHAPE_ISOMETRIC)
	_build_perimeter(terrain)


## Cancels shared diamond edges instead of enclosing empty space with a rectangle.
func _build_perimeter(terrain: TileMapLayer) -> void:
	var half_size := Vector2(terrain.tile_set.tile_size) * 0.5
	var corners := PackedVector2Array([
		Vector2(0, -half_size.y), Vector2(half_size.x, 0),
		Vector2(0, half_size.y), Vector2(-half_size.x, 0),
	])
	var edges: Dictionary = {}
	for cell in terrain.get_used_cells():
		var center := terrain.map_to_local(cell)
		for i in range(4):
			var a := terrain.to_global(center + corners[i])
			var b := terrain.to_global(center + corners[(i + 1) % 4])
			var key := _edge_key(a, b)
			if edges.has(key):
				edges.erase(key)
			else:
				edges[key] = PackedVector2Array([to_local(a), to_local(b)])
	for edge: PackedVector2Array in edges.values():
		var segment := SegmentShape2D.new()
		segment.a = edge[0]
		segment.b = edge[1]
		var collider := CollisionShape2D.new()
		collider.shape = segment
		add_child(collider)


## Uses an order-independent key so neighboring cells cancel the same edge.
func _edge_key(a: Vector2, b: Vector2) -> String:
	var start := a.snapped(Vector2(0.001, 0.001))
	var end := b.snapped(Vector2(0.001, 0.001))
	if start.x > end.x or (start.x == end.x and start.y > end.y):
		var swap := start
		start = end
		end = swap
	return "%s:%s" % [start, end]
