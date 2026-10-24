extends SceneTree

## Exercises real physics against the terrain perimeter, including shared seams.
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var map := load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate() as Node2D
	root.add_child(map)
	var boundary := map.get_node("MapBoundaries") as StaticBody2D
	var terrain := map.get_node("isometric_base") as TileMapLayer
	_check(boundary.get_child_count() > 0, "Main scene must have perimeter collisions")
	var probe := CharacterBody2D.new()
	probe.collision_layer = 2
	probe.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	probe.add_child(shape)
	root.add_child(probe)
	await physics_frame
	await physics_frame
	# Cross each edge at sprint-sized steps; the world body must stop the motion.
	for child in boundary.get_children():
		var segment := (child as CollisionShape2D).shape as SegmentShape2D
		var midpoint := boundary.to_global((segment.a + segment.b) * 0.5)
		var normal := (segment.b - segment.a).orthogonal().normalized()
		for side in [-1.0, 1.0]:
			var hit := KinematicCollision2D.new()
			var start := Transform2D(0.0, midpoint + normal * 24.0 * side)
			_check(probe.test_move(start, -normal * 48.0 * side, hit), "Perimeter edge allowed crossing")
			_check(hit.get_collider() == boundary, "Expected collision with the boundary")
	print("[PASS] Main scene perimeter blocks motion along every exposed edge")
	# Every adjacent cell seam should remain traversable, with no internal wall.
	var centers: Dictionary = {}
	for cell in terrain.get_used_cells():
		centers[terrain.map_to_local(cell)] = true
	var seam_count := 0
	var half := Vector2(terrain.tile_set.tile_size) * 0.5
	for center: Vector2 in centers:
		for offset in [Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
			if centers.has(center + offset):
				var midpoint := terrain.to_global(center + offset * 0.5)
				var ray := PhysicsRayQueryParameters2D.create(midpoint - offset.normalized() * 10, midpoint + offset.normalized() * 10, 1)
				var result := root.world_2d.direct_space_state.intersect_ray(ray)
				_check(result.is_empty() or result.collider != boundary, "Internal terrain seam was blocked")
				seam_count += 1
	_check(seam_count > 0, "Must exercise neighboring terrain cells")
	print("[PASS] %d internal seams remain open" % seam_count)
	for actor in [map.get_node("Player"), map.get_node("Playmates/Junjun")]:
		_check((actor.collision_mask & boundary.collision_layer) != 0, "Actor must collide with perimeter")
	print("[PASS] Player and NPC collision masks include the boundary")
	probe.free()
	map.free()
	if failures == 0:
		print("ALL MAP BOUNDARY TESTS PASSED")
	quit(1 if failures else 0)
