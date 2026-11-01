class_name VillagePaths
extends Node2D

## Shared authored circulation route; lamps stay beyond its 96px clear width.
const LOOP := [Vector2(-230, 115), Vector2(-230, -40), Vector2(100, -75), Vector2(650, -60), Vector2(680, 220), Vector2(300, 330), Vector2(-160, 280), Vector2(-230, 115)]
const POSTS := [Vector2(-300, 110), Vector2(25, -145), Vector2(740, 210), Vector2(310, 400)]
const APPROACHES := {"House": Vector2(680, 220), "House2": Vector2(-230, -40), "House3": Vector2(650, -60), "House4": Vector2(-230, 115), "House5": Vector2(-230, -40)}

var dirt_ribbon: ImageTexture

func _ready() -> void:
	z_index = -1
	var source: Texture2D = preload("res://assets/sprites/environment/crayon/terrain/dirt_v001.png")
	dirt_ribbon = ImageTexture.create_from_image(source.get_image().get_region(Rect2i(68, 36, 120, 56)))
	var ground: TileMapLayer = get_parent().get_node("isometric_base")
	# Paths replace the broad cross of dirt tiles with a legible village loop.
	for cell in ground.get_used_cells(): ground.set_cell(cell, 0, Vector2i.ZERO)
	_add_path(PackedVector2Array(LOOP), 108.0)
	for house_name in APPROACHES:
		var house: House = get_parent().get_node(house_name)
		_add_path(PackedVector2Array([house.get_front_door_position(), house.get_front_door_position() + Vector2(0, 36), APPROACHES[house_name]]), 72.0)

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
