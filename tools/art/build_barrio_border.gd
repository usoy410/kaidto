extends SceneTree

## Bakes the BarrioBorder scene with editable real nodes:
## - Snug border forest (3 tight rows)
## - Resizable creek Polygon2D with banks and animated water shader
## - Winding forest trail with a 140px cleared corridor through the trees
## Run with: godot --headless --path . -s tools/art/build_barrio_border.gd

func _init() -> void:
	var border_root := Node2D.new()
	border_root.name = "BarrioBorder"
	border_root.z_index = 0
	var border_script: Script = load("res://scenes/world/environment/barrio_border.gd")
	border_root.set_script(border_script)

	var tree_tex: Texture2D = load("res://assets/sprites/environment/crayon/props/base_tree_v001.png")
	var bush_tex: Texture2D = load("res://assets/sprites/environment/crayon/props/hiding_bush_v001.png")
	var rock_tex: Texture2D = load("res://assets/sprites/environment/crayon/props/rock_cluster_v001.png")
	var dirt_tex: Texture2D = load("res://assets/sprites/environment/crayon/terrain/dirt_v001.png")
	var dirt_ribbon: ImageTexture = ImageTexture.create_from_image(dirt_tex.get_image().get_region(Rect2i(68, 36, 120, 56)))
	var water_shader: Shader = load("res://scenes/world/environment/crayon_water.gdshader")

	var corners := [
		Vector2(-1280, 64),
		Vector2(128, -640),
		Vector2(1536, 64),
		Vector2(128, 768),
		Vector2(-1280, 64)
	]
	var center := Vector2(128, 64)

	# 1. Dark green outer backdrop
	var back := Polygon2D.new()
	back.name = "GroundBackdrop"
	var expanded := PackedVector2Array()
	for p in corners:
		expanded.append(center + (p - center) * 1.85)
	back.polygon = expanded
	back.color = Color("687b40")
	back.z_index = -2
	border_root.add_child(back)
	back.owner = border_root

	# 2. Decorative outer grass floor
	var forest_floor := TileMapLayer.new()
	forest_floor.name = "DecorativeForestFloor"
	var ground_scene: PackedScene = load("res://scenes/world/barrio_map/crayon_ground.tscn")
	var ground_instance: TileMapLayer = ground_scene.instantiate()
	forest_floor.tile_set = ground_instance.tile_set
	forest_floor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for x in range(-9, 10):
		for y in range(-9, 10):
			if absi(x) > 5 or absi(y) > 5:
				forest_floor.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	ground_instance.free()
	border_root.add_child(forest_floor)
	forest_floor.owner = border_root

	# 3. Earth bank boundary lines
	var earth_banks := Node2D.new()
	earth_banks.name = "EarthBanks"
	border_root.add_child(earth_banks)
	earth_banks.owner = border_root

	# 4. Forest Sprites container
	var forest := Node2D.new()
	forest.name = "ForestSprites"
	forest.z_index = 0
	forest.y_sort_enabled = true

	# 5. Creek container
	var creek := Node2D.new()
	creek.name = "Creek"
	border_root.add_child(creek)
	creek.owner = border_root

	# Trail definition: a scenic path into the northeast forest
	var forest_trail_points := PackedVector2Array([
		Vector2(650, -60),
		Vector2(750, -200),
		Vector2(880, -380),
		Vector2(1020, -520)
	])

	var rng := RandomNumberGenerator.new()
	rng.seed = 1994
	var tree_index := 0
	var bush_index := 0

	for i in range(corners.size() - 1):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var middle: Vector2 = (a + b) * 0.5
		var outward: Vector2 = (b - a).orthogonal().normalized()
		if outward.dot(middle - center) < 0.0:
			outward = -outward

		var is_southeast := middle.x > center.x and middle.y > center.y

		if is_southeast:
			# Creek edge: width 115px, starting snug on [a, b]
			var creek_width := 115.0
			var water := Polygon2D.new()
			water.name = "Water"
			water.polygon = PackedVector2Array([a, b, b + outward * creek_width, a + outward * creek_width])
			water.color = Color("668d8c")
			water.uv = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			var mat := ShaderMaterial.new()
			mat.shader = water_shader
			water.material = mat
			creek.add_child(water)
			water.owner = border_root

			var bank_inner := Line2D.new()
			bank_inner.name = "BankInner"
			bank_inner.points = PackedVector2Array([a, b])
			bank_inner.width = 16.0
			bank_inner.default_color = Color("987347")
			creek.add_child(bank_inner)
			bank_inner.owner = border_root

			var bank_outer := Line2D.new()
			bank_outer.name = "BankOuter"
			bank_outer.points = PackedVector2Array([a + outward * creek_width, b + outward * creek_width])
			bank_outer.width = 16.0
			bank_outer.default_color = Color("987347")
			creek.add_child(bank_outer)
			bank_outer.owner = border_root

			var scatter_count := int(a.distance_to(b) / 55.0)
			for s in range(scatter_count + 1):
				var at: Vector2 = a.lerp(b, float(s) / scatter_count)
				# Scatter on outer bank
				var rock := Sprite2D.new()
				bush_index += 1
				rock.name = "CreekScatter_" + str(bush_index)
				rock.texture = rock_tex if s % 3 == 0 else bush_tex
				rock.position = at + outward * (creek_width + rng.randf_range(8.0, 22.0))
				rock.scale = Vector2.ONE * rng.randf_range(0.32, 0.46)
				rock.offset.y = -rock.texture.get_height() * 0.3
				rock.z_index = 0
				forest.add_child(rock)

			var ripples_node := Node2D.new()
			ripples_node.name = "Ripples"
			creek.add_child(ripples_node)
			ripples_node.owner = border_root
			for r in range(1, 16):
				var ripple := Line2D.new()
				ripple.name = "Ripple_" + str(r)
				var rat: Vector2 = a.lerp(b, float(r) / 16.0) + outward * (28.0 + (r % 3) * 24.0)
				ripple.points = PackedVector2Array([rat, rat + Vector2(18, -9), rat + Vector2(36, -9)])
				ripple.width = 2.0
				ripple.default_color = Color(0.73, 0.82, 0.72, 0.4)
				ripples_node.add_child(ripple)
				ripple.owner = border_root
		else:
			# Earth bank line on boundary
			var bank := Line2D.new()
			bank.name = "BankLine_" + str(i)
			bank.points = PackedVector2Array([a, b])
			bank.width = 13.0
			bank.default_color = Color("82633f")
			earth_banks.add_child(bank)
			bank.owner = border_root

			# Forest trees: 3 snug rows
			var count := int(a.distance_to(b) / 95.0)
			for row in range(3):
				for k in range(count + 1):
					var t := clampf((float(k) + rng.randf_range(-0.15, 0.15)) / count, 0.0, 1.0)
					var at: Vector2 = a.lerp(b, t)

					# Distance from boundary: Row 0 is 28px out, Row 1 is 75px out, Row 2 is 135px out
					var base_dist: float = 28.0 if row == 0 else (75.0 if row == 1 else 135.0)
					var pos: Vector2 = at + outward * (base_dist + rng.randf_range(-6.0, 14.0))

					# Check if position is on the forest trail corridor
					var on_trail := false
					for pt in forest_trail_points:
						if pos.distance_to(pt) < 68.0:
							on_trail = true
							break
					if on_trail:
						continue

					var sprite := Sprite2D.new()
					var is_bush := (row == 0 and rng.randf() < 0.65)
					if is_bush:
						bush_index += 1
						sprite.name = "BorderBush_" + str(bush_index)
						sprite.texture = bush_tex
						sprite.scale = Vector2.ONE * rng.randf_range(0.75, 1.05)
						sprite.offset.y = -sprite.texture.get_height() * 0.4
					else:
						tree_index += 1
						sprite.name = "BorderTree_" + str(tree_index)
						sprite.texture = tree_tex
						sprite.scale = Vector2.ONE * rng.randf_range(0.72, 0.94)
						sprite.offset.y = -sprite.texture.get_height() * 0.45
						sprite.modulate = Color("a9bb83") if row == 2 else Color.WHITE

					sprite.flip_h = k % 2 == 0
					sprite.position = pos
					sprite.z_index = 0
					forest.add_child(sprite)

	# 6. Forest Trail Line2D Ribbon
	var trail := Line2D.new()
	trail.name = "ForestTrail"
	trail.points = forest_trail_points
	trail.width = 68.0
	trail.texture = dirt_ribbon
	trail.texture_mode = Line2D.LINE_TEXTURE_TILE
	trail.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	trail.antialiased = true
	trail.z_index = -2
	border_root.add_child(trail)
	trail.owner = border_root

	# Save packed BarrioBorder scene (ground elements)
	var scene := PackedScene.new()
	assert(scene.pack(border_root) == OK)
	var border_path := "res://scenes/world/environment/barrio_border.tscn"
	assert(ResourceSaver.save(scene, border_path) == OK)
	print("Baked BarrioBorder scene successfully to: ", border_path)

	# Inject ForestSprites into Props in barrio_map.tscn for unified Y-sorting
	var map_scene: PackedScene = load("res://scenes/world/barrio_map/barrio_map.tscn")
	var map: Node2D = map_scene.instantiate()
	var props: Node2D = map.get_node("Props")
	var old_forest = props.get_node_or_null("ForestSprites")
	if old_forest != null:
		props.remove_child(old_forest)
		old_forest.free()
	props.add_child(forest)
	forest.owner = map
	for child in forest.get_children():
		child.owner = map

	var new_map_scene := PackedScene.new()
	assert(new_map_scene.pack(map) == OK)
	assert(ResourceSaver.save(new_map_scene, "res://scenes/world/barrio_map/barrio_map.tscn") == OK)
	print("Saved updated barrio_map.tscn with ForestSprites in Props!")

	map.free()
	border_root.free()
	quit()
