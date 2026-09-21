class_name GroundOccluder2D
extends LightOccluder2D

## Helper node that automatically generates or manages ground-level 2D light occluders.
## Can automatically construct an OccluderPolygon2D from a sibling or target CollisionShape2D
## (CapsuleShape2D, CircleShape2D, RectangleShape2D, ConvexPolygonShape2D), ensuring new assets
## (trees, rocks, buildings) instantly have accurate 360-degree shadows without manual vertex drawing.

## Optional direct reference to the collision shape to match.
## If null, searches for a sibling CollisionShape2D in the same parent.
@export var target_collision_shape: CollisionShape2D

## Number of perimeter vertices to sample when approximating curved shapes (capsules, circles).
@export_range(4, 32, 2) var curve_segments: int = 12

## When true, automatically builds the polygon from collision shape if occluder is null.
@export var auto_generate_from_collision: bool = true


func _ready() -> void:
	if occluder == null and auto_generate_from_collision:
		generate_from_collision()
	elif occluder != null:
		# Ensure 360-degree occlusion without accidental backface culling
		occluder.cull_mode = OccluderPolygon2D.CULL_DISABLED


## Procedurally constructs an OccluderPolygon2D matching the target CollisionShape2D.
func generate_from_collision() -> void:
	var col := _find_collision_shape()
	if col == null or col.shape == null:
		return

	var pts := _build_polygon_from_shape(col)
	if pts.is_empty():
		return

	var poly := OccluderPolygon2D.new()
	poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
	poly.polygon = pts
	occluder = poly


## Finds the target CollisionShape2D node.
func _find_collision_shape() -> CollisionShape2D:
	if target_collision_shape != null:
		return target_collision_shape
	var parent := get_parent()
	if parent != null:
		for child in parent.get_children():
			if child is CollisionShape2D and child != self:
				return child
	return null


## Builds a PackedVector2Array hugging the collision shape footprint in local coordinates.
func _build_polygon_from_shape(col_node: CollisionShape2D) -> PackedVector2Array:
	var shape := col_node.shape
	var pts := PackedVector2Array()
	var xform: Transform2D = col_node.transform

	if shape is CapsuleShape2D:
		var r: float = shape.radius
		var half_h: float = maxf(0.0, (shape.height * 0.5) - r)
		var half_count: int = curve_segments / 2
		# Top semicircle
		for i in range(half_count):
			var angle := PI + (PI * float(i) / float(half_count - 1))
			pts.append(xform * (Vector2(0.0, -half_h) + Vector2(cos(angle), sin(angle)) * r))
		# Bottom semicircle
		for i in range(half_count):
			var angle := (PI * float(i) / float(half_count - 1))
			pts.append(xform * (Vector2(0.0, half_h) + Vector2(cos(angle), sin(angle)) * r))

	elif shape is CircleShape2D:
		var r: float = shape.radius
		for i in range(curve_segments):
			var angle := (TAU * float(i) / float(curve_segments))
			pts.append(xform * (Vector2(cos(angle), sin(angle)) * r))

	elif shape is RectangleShape2D:
		var ext: Vector2 = shape.size * 0.5
		pts.append(xform * Vector2(-ext.x, -ext.y))
		pts.append(xform * Vector2(ext.x, -ext.y))
		pts.append(xform * Vector2(ext.x, ext.y))
		pts.append(xform * Vector2(-ext.x, ext.y))

	elif shape is ConvexPolygonShape2D:
		for pt in shape.points:
			pts.append(xform * pt)

	return pts
