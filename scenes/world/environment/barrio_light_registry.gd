class_name BarrioLightRegistry
extends Node

## Invalidate on light additions/removals instead of traversing the map every frame.
var _dirty := true
var _nodes: Array[Node] = []

func _ready() -> void:
	get_tree().node_added.connect(_on_node_changed)
	get_tree().node_removed.connect(_on_node_changed)

func _on_node_changed(node: Node) -> void:
	if node is PointLight2D: _dirty = true

func nodes() -> Array[Node]:
	if _dirty:
		_nodes = get_parent().get_parent().find_children("*", "PointLight2D", true, false)
		_dirty = false
	return _nodes
