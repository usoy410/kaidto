@tool
class_name BarrioBorder
extends Node2D

## Border environment controller managing boundary forest, creek, and ground.
## Connects to authored subscene nodes in barrio_border.tscn or generates them if missing.
const TREE = preload("res://assets/sprites/environment/crayon/props/base_tree_v001.png")
const BUSH = preload("res://assets/sprites/environment/crayon/props/hiding_bush_v001.png")

var outline := PackedVector2Array()
var creek_start := Vector2.ZERO
var creek_end := Vector2.ZERO
var water_material: ShaderMaterial
var ripple_tweens: Array[Tween] = []
var forest: Node2D

func _ready() -> void:
	z_index = 0
	_compute_outline()

	var parent := get_parent()
	if parent != null and parent.has_node("Props/ForestSprites"):
		forest = parent.get_node("Props/ForestSprites")
	elif parent != null and parent.has_node("Props"):
		forest = parent.get_node("Props")
	elif has_node("ForestSprites"):
		forest = get_node("ForestSprites")

	var water := get_node_or_null("Creek/Water") as Polygon2D
	if water != null:
		water_material = water.material as ShaderMaterial
	_setup_ripples()

## Computes the perimeter convex hull around the playable isometric base.
func _compute_outline() -> void:
	var corners := PackedVector2Array()
	var parent := get_parent()
	var terrain: TileMapLayer = parent.get_node_or_null("isometric_base") if parent != null else null
	if terrain != null:
		for cell in terrain.get_used_cells():
			var center := terrain.map_to_local(cell)
			for offset in [Vector2(-128, 0), Vector2(128, 0), Vector2(0, -64), Vector2(0, 64)]:
				corners.append(center + offset)
	if corners.is_empty():
		corners = PackedVector2Array([
			Vector2(-1280, 64), Vector2(128, -640), Vector2(1536, 64),
			Vector2(128, 768), Vector2(-1280, 64)
		])
	outline = Geometry2D.convex_hull(corners)
	if outline.size() >= 4:
		creek_start = outline[2]
		creek_end = outline[3]

## Starts gentle ripple tweens at runtime (bypassed in editor mode).
func _setup_ripples() -> void:
	if Engine.is_editor_hint(): return
	var ripples_node := get_node_or_null("Creek/Ripples")
	if ripples_node == null: return
	var i := 0
	for ripple in ripples_node.get_children():
		if ripple is Line2D:
			i += 1
			var tween := create_tween().set_loops()
			ripple_tweens.append(tween)
			tween.tween_property(ripple, "position", Vector2(10, -5), 2.0 + i * 0.07)
			tween.tween_property(ripple, "position", Vector2.ZERO, 2.0 + i * 0.07)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var service := get_parent().get_node_or_null("BarrioLighting") as BarrioLighting
	var gentle := service != null and service.reduced_effects
	if water_material != null:
		water_material.set_shader_parameter("gentle", gentle)
	for tween in ripple_tweens:
		if gentle:
			tween.pause()
		elif not tween.is_running():
			tween.play()
