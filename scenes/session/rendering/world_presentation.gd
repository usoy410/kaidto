class_name WorldPresentation
extends Control

## Only the world texture is downscaled. CanvasLayer HUDs render in the window.
var world: Node2D
var world_viewport: SubViewport
var container: SubViewportContainer
var layers: Array[CanvasLayer] = []

func _ready() -> void:
	GraphicsProfile.adaptive_active = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container = SubViewportContainer.new()
	container.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(container)
	world_viewport = SubViewport.new()
	world_viewport.disable_3d = true
	world_viewport.world_2d = World2D.new()
	world_viewport.size_2d_override_stretch = true
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(world_viewport)
	resize_world()
	world = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world_viewport.add_child(world)
	get_tree().node_added.connect(_on_node_added)
	for layer in world.find_children("*","CanvasLayer",true,false): _bind_layer(layer)
	resized.connect(resize_world)
	get_window().size_changed.connect(resize_world)

func resize_world() -> void:
	if world_viewport == null: return
	var logical := get_viewport_rect().size
	var pixels := Vector2(get_window().size)
	world_viewport.size = Vector2i((pixels * GraphicsProfile.scale_factor()).round().max(Vector2(2,2)))
	world_viewport.size_2d_override = Vector2i(logical)
	container.size = Vector2(world_viewport.size)
	container.scale = logical / container.size

func _on_node_added(node: Node) -> void:
	if node is CanvasLayer: _bind_layer.call_deferred(node)

func _bind_layer(layer: CanvasLayer) -> void:
	if not is_instance_valid(layer) or not world.is_ancestor_of(layer) or layers.has(layer): return
	layers.append(layer)
	layer.custom_viewport = get_tree().root
	# Restore the original viewport before CanvasLayer's exit notification.
	# Godot 4.7 connects parent-order notifications against that original viewport.
	layer.tree_exiting.connect(func():
		layer.custom_viewport = world_viewport
		layers.erase(layer), CONNECT_ONE_SHOT)

func _exit_tree() -> void:
	GraphicsProfile.adaptive_active = false
