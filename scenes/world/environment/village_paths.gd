@tool
class_name VillagePaths
extends Node2D

## Shared authored circulation route; lamps stay beyond its 96px clear width.
## Runs in-editor (@tool) to ensure level designers have full WYSIWYG view of village paths.
const LOOP := [Vector2(-230, 115), Vector2(-230, -40), Vector2(100, -75), Vector2(650, -60), Vector2(680, 220), Vector2(300, 330), Vector2(-160, 280), Vector2(-230, 115)]
const COURT_TRAIL := [Vector2(100, -75), Vector2(200, -151), Vector2(193, -255), Vector2(206, -351), Vector2(202, -436), Vector2(128, -418)]
const POSTS := [Vector2(-300, 85), Vector2(25, -145), Vector2(740, 210), Vector2(310, 400)]
const APPROACHES := {"House": Vector2(680, 220), "House2": Vector2(-230, -40), "House3": Vector2(650, -60), "House4": Vector2(-230, 115), "House5": Vector2(-230, -40)}

var dirt_ribbon: ImageTexture

func _ready() -> void:
	z_index = -1
	_build_paths()

## Constructs or rebuilds the dirt loop and house approach ribbons.
func _build_paths() -> void:
	# Clean up any previously generated ribbon paths
	for child in get_children():
		child.queue_free()

	var source: Texture2D = preload("res://assets/sprites/environment/crayon/terrain/dirt_v001.png")
	if source == null:
		return
	dirt_ribbon = ImageTexture.create_from_image(source.get_image().get_region(Rect2i(68, 36, 120, 56)))

	var parent := get_parent()
	if parent != null:
		var ground: TileMapLayer = parent.get_node_or_null("isometric_base")
		if ground != null:
			# Paths ensure all used cells show grass underneath the ribbon paths
			for cell in ground.get_used_cells():
				if ground.get_cell_source_id(cell) != 0:
					ground.set_cell(cell, 0, Vector2i.ZERO)

	_add_path(PackedVector2Array(LOOP), 108.0)
	_add_path(PackedVector2Array(COURT_TRAIL), 76.0)
	if parent != null:
		for house_name in APPROACHES:
			var house: Node = parent.get_node_or_null(house_name)
			if house != null:
				var door_pos: Vector2
				if house.has_method("get_front_door_position"):
					door_pos = house.get_front_door_position()
				else:
					door_pos = house.position + Vector2(0, 36)
				_add_path(PackedVector2Array([door_pos, door_pos + Vector2(0, 36), APPROACHES[house_name]]), 72.0)

## Instantiates dual Line2D ribbons (core + fringe) for antialiased organic dirt edges.
func _add_path(points: PackedVector2Array, width: float) -> void:
	for fringe in [true, false]:
		var path := Line2D.new()
		path.points = points
		path.width = width + 8.0 if fringe else width
		path.texture = dirt_ribbon
		path.texture_mode = Line2D.LINE_TEXTURE_TILE
		path.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		path.joint_mode = Line2D.LINE_JOINT_ROUND
		path.begin_cap_mode = Line2D.LINE_CAP_ROUND
		path.end_cap_mode = Line2D.LINE_CAP_ROUND
		path.antialiased = true
		path.modulate = Color(0.8, 0.7, 0.45, 0.55) if fringe else Color.WHITE
		add_child(path)
