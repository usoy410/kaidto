@tool
class_name HouseLightOpening
extends Node2D

## Reusable light socket authored in the original house texture's pixel space.
## The solid building art and colliders stay intact. Only the aperture is emissive.
@export var aperture := PackedVector2Array()
@export var exit_position := Vector2.ZERO
@export var outward := Vector2(0.9, 0.45)
@export var radius := 150.0
@export var bulb_pixel := Vector2.ZERO
var overlay: Polygon2D
var bulb: Sprite2D
var spill: BarrioLight

func build(house: House, service: BarrioLighting) -> void:
	var sprite := house.sprite
	var offset := sprite.offset - sprite.texture.get_size() * 0.5
	overlay = Polygon2D.new()
	var vertices := PackedVector2Array()
	for point in aperture: vertices.append(point + offset)
	overlay.polygon = vertices
	overlay.uv = aperture
	overlay.texture = sprite.texture
	var material := ShaderMaterial.new()
	material.shader = preload("res://scenes/world/environment/lit_aperture.gdshader")
	overlay.material = material
	sprite.add_child(overlay)
	if bulb_pixel != Vector2.ZERO:
		bulb = Sprite2D.new()
		bulb.texture = preload("res://scenes/world/environment/soft_light.tres")
		bulb.position = bulb_pixel + offset
		bulb.scale = Vector2(0.07, 0.07)
		var glow := CanvasItemMaterial.new()
		glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		bulb.material = glow
		sprite.add_child(bulb)
	spill = BarrioLight.new()
	spill.name = house.name + name + "Spill"
	spill.radius = radius
	spill.spill_direction = house.global_transform.basis_xform(outward).normalized()
	spill.directional_spill = true
	spill.strength = 0.8
	service.get_parent().add_child(spill)
	spill.global_position = house.to_global(exit_position)
	service.lights.append(spill)

func update_glow(level: float, blackout: bool) -> void:
	if overlay == null: return
	overlay.visible = not blackout and level > 0.001
	overlay.modulate.a = level * 0.88
	if bulb != null:
		bulb.visible = overlay.visible
		bulb.modulate = Color(1.0, 0.72, 0.32, level)

func _ready() -> void:
	set_process(Engine.is_editor_hint())

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var house := get_parent()
	var sprite := house.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null or sprite.texture == null: return
	var points := PackedVector2Array()
	for point in aperture:
		points.append(sprite.transform * (point + sprite.offset - sprite.texture.get_size() * 0.5))
	if points.size() >= 3: draw_colored_polygon(points, Color(1, 0.65, 0.2, 0.4))
	draw_circle(exit_position, 4, Color.ORANGE)
	draw_line(exit_position, exit_position + outward.normalized() * 45.0, Color.ORANGE, 2.0)
