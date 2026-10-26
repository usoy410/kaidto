extends Node2D

## A small visual review space for asset scale, movement and the shared palette.
## Environment sprites here are samples; production collisions stay in barrio_map.
const TERRAIN := "res://assets/sprites/environment/crayon/terrain/"
const PROPS := "res://assets/sprites/environment/crayon/props/"

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("f4ead6"))
	var ground := Node2D.new()
	ground.z_index = -2
	add_child(ground)
	for row in range(-3, 4):
		for column in range(-3, 4):
			var kind := "dirt" if absi(column) <= 1 else "grass"
			var tile := Sprite2D.new()
			tile.texture = load(TERRAIN + kind + "_v001.png")
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tile.position = Vector2(540, 430) + Vector2(column - row, (column + row) * 0.5) * 78
			tile.scale = Vector2.ONE * 0.62
			ground.add_child(tile)
	var world := Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_add_prop(world, "res://assets/sprites/objects/buildings/crayon/nipa_house_v001.png", Vector2(335, 430), Vector2(256, 496), 0.72)
	_add_prop(world, PROPS + "base_tree_v001.png", Vector2(785, 437), Vector2(136, 370), 0.9)
	_add_prop(world, PROPS + "hiding_bush_v001.png", Vector2(755, 565), Vector2(104, 138), 0.9)
	var player := preload("res://scenes/characters/player/player.tscn").instantiate()
	player.name = "Player"
	player.position = Vector2(530, 475)
	player.get_node("Camera2D").enabled = false
	world.add_child(player)
	_label("Kaidto · Crayon art preview", Vector2(35, 20), 32)
	_label("WASD / arrows: move   Shift: run   Ctrl: crouch", Vector2(35, 655), 22)
	_label("Character + environment samples", Vector2(35, 60), 20)


## Foot anchors make sprite height independent of placement and Y sorting.
func _add_prop(parent: Node2D, path: String, feet: Vector2, anchor: Vector2, size: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.centered = false
	sprite.offset = -anchor
	sprite.position = feet
	sprite.scale = Vector2.ONE * size
	parent.add_child(sprite)


func _label(text: String, at: Vector2, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("593b28"))
	label.z_index = 20
	add_child(label)
