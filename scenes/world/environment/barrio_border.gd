@tool
class_name BarrioBorder
extends Node2D

## Decoration is outside the existing collision perimeter, never a hiding/base node.
## Reuses the established crayon art rather than introducing a different forest style.
## Runs in-editor (@tool) to provide accurate border/creek visibility in the 2D viewport.
const TREE = preload("res://assets/sprites/environment/crayon/props/base_tree_v001.png")
const BUSH = preload("res://assets/sprites/environment/crayon/props/hiding_bush_v001.png")
var outline := PackedVector2Array()
var creek_start := Vector2.ZERO
var creek_end := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var water_material: ShaderMaterial
var ripple_tweens: Array[Tween] = []
var forest: Node2D

func _ready() -> void:
	z_index = -2
	rng.seed = 1994
	for child in get_children():
		child.queue_free()
	ripple_tweens.clear()

	forest = Node2D.new()
	forest.name = "ForestSprites"
	forest.z_index = 2 # Border root -2 + 2 = 0, above ground -1.
	forest.y_sort_enabled = true
	add_child(forest)
	var parent := get_parent()
	if parent == null: return
	var terrain: TileMapLayer = parent.get_node_or_null("isometric_base")
	if terrain == null: return
	var corners := PackedVector2Array()
	for cell in terrain.get_used_cells():
		var center := terrain.map_to_local(cell)
		for offset in [Vector2(-128, 0), Vector2(128, 0), Vector2(0, -64), Vector2(0, 64)]:
			corners.append(center + offset)
	outline = Geometry2D.convex_hull(corners)
	var center := Vector2(128, 64)
	var back := Polygon2D.new()
	var expanded := PackedVector2Array()
	for point in outline: expanded.append(center + (point - center) * 2.2)
	back.polygon = expanded
	back.color = Color("687b40")
	add_child(back)
	# Painted ground continues under the forest; this layer has no collision and
	# is deliberately separate from the authoritative playable TileMapLayer.
	var forest_floor := TileMapLayer.new()
	forest_floor.name = "DecorativeForestFloor"
	forest_floor.tile_set = terrain.tile_set
	forest_floor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for x in range(-10, 11):
		for y in range(-10, 11):
			if absi(x) > 5 or absi(y) > 5:
				forest_floor.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	add_child(forest_floor)
	for i in range(outline.size() - 1):
		var a := outline[i]
		var b := outline[i + 1]
		var middle := (a + b) * 0.5
		var outward := (b - a).orthogonal().normalized()
		if outward.dot(middle - center) < 0.0: outward = -outward
		var southeast := middle.x > center.x and middle.y > center.y
		if southeast:
			creek_start = a
			creek_end = b
			_add_creek(a, b, outward)
		else:
			_add_forest(a, b, outward)

func _add_forest(a: Vector2, b: Vector2, outward: Vector2) -> void:
	var count := int(a.distance_to(b) / 100.0)
	for row in range(3):
		for i in range(count + 1):
			var at := a.lerp(b, clampf((float(i) + rng.randf_range(-0.2, 0.2)) / count, 0.0, 1.0))
			# Trees behind the north edge; low shrubs along southern edges avoid covering paths.
			var sprite := Sprite2D.new()
			sprite.texture = TREE if outward.y < 0.0 or row > 0 else BUSH
			sprite.scale = Vector2.ONE * rng.randf_range(0.68, 0.91)
			sprite.offset.y = -sprite.texture.get_height() * 0.45
			sprite.flip_h = i % 2 == 0
			sprite.modulate = Color("a9bb83") if row > 0 else Color.WHITE
			# Keep the complete image outside the ground half-plane. Merely lowering
			# Z hides the canopy under terrain; merely raising Z covers the route.
			var rect := sprite.get_rect()
			var inward := 0.0
			for corner in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
				inward = maxf(inward, -Vector2(corner * sprite.scale).dot(outward))
			sprite.position = at + outward * (inward + 20.0 + row * 85.0 + rng.randf_range(0.0, 24.0))
			sprite.set_meta("border_point", at)
			sprite.set_meta("outward", outward)
			forest.add_child(sprite)
	_add_bank_scatter(a, b, outward)
	# A visible earth bank lies exactly on the physical boundary.
	var bank := Line2D.new()
	bank.points = PackedVector2Array([a, b])
	bank.width = 13.0
	bank.default_color = Color("82633f")
	add_child(bank)

func _add_creek(a: Vector2, b: Vector2, outward: Vector2) -> void:
	var water := Polygon2D.new()
	water.polygon = PackedVector2Array([a, b, b + outward * 180.0, a + outward * 180.0])
	water.color = Color("668d8c")
	water.uv = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://scenes/world/environment/crayon_water.gdshader")
	water.material = water_material
	add_child(water)
	_add_bank_scatter(a, b, outward)
	_add_bank_scatter(a + outward * 185.0, b + outward * 185.0, outward)
	for distance in [0.0, 180.0]:
		var bank := Line2D.new()
		bank.points = PackedVector2Array([a + outward * distance, b + outward * distance])
		bank.width = 18.0
		bank.default_color = Color("987347")
		add_child(bank)
	for i in range(1, 20):
		var ripple := Line2D.new()
		var at := a.lerp(b, float(i) / 20.0) + outward * (45.0 + (i % 3) * 34.0)
		ripple.points = PackedVector2Array([at, at + Vector2(20, -10), at + Vector2(40, -10)])
		ripple.width = 2.0
		ripple.default_color = Color(0.73, 0.82, 0.72, 0.4)
		add_child(ripple)
		if not Engine.is_editor_hint():
			var tween := create_tween().set_loops()
			ripple_tweens.append(tween)
			tween.tween_property(ripple, "position", Vector2(10, -5), 2.0 + i * 0.07)
			tween.tween_property(ripple, "position", Vector2.ZERO, 2.0 + i * 0.07)

func _add_bank_scatter(a: Vector2, b: Vector2, outward: Vector2) -> void:
	var count := int(a.distance_to(b) / 55.0)
	for i in count + 1:
		var sprite := Sprite2D.new()
		sprite.texture = preload("res://assets/sprites/environment/crayon/props/rock_cluster_v001.png") if i % 3 == 0 else BUSH
		sprite.position = a.lerp(b, float(i) / count) + outward * rng.randf_range(14.0, 30.0)
		sprite.scale = Vector2.ONE * rng.randf_range(0.30, 0.48)
		sprite.offset.y = -sprite.texture.get_height() * 0.3
		forest.add_child(sprite)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var service := get_parent().get_node_or_null("BarrioLighting") as BarrioLighting
	var gentle := service != null and service.reduced_effects
	if water_material != null: water_material.set_shader_parameter("gentle", gentle)
	for tween in ripple_tweens:
		if gentle: tween.pause()
		elif not tween.is_running(): tween.play()
