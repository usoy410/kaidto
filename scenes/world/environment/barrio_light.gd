@tool
class_name BarrioLight
extends Node2D

## A fixed light's gameplay footprint is stable; visible flicker is cosmetic only.
@export var radius := 180.0
@export var strength := 1.0
@export var fixture_height := 44.0
@export var fixture_texture: Texture2D
@export var bulb_offset := Vector2.ZERO
@export var directional_spill := false
@export var spill_direction := Vector2.RIGHT
## Physical collision radius for solid ground fixtures (e.g. wooden light posts).
@export var collision_radius := 0.0
## Local offset for the physical collision footprint relative to fixture origin.
@export var collision_offset := Vector2.ZERO
var glow: Sprite2D
var core: Sprite2D
var illumination := 0.0
var lamp: PointLight2D
var fixture: Sprite2D
var collider_body: StaticBody2D

func _ready() -> void:
	add_to_group("barrio_lights")
	if collision_radius > 0.0:
		# ponytail: simple circle collider at pole base; upgrade to custom polygon if asymmetric post base needed.
		collider_body = StaticBody2D.new()
		collider_body.name = "ColliderBody"
		collider_body.collision_layer = 1
		collider_body.collision_mask = 0
		var col_shape := CollisionShape2D.new()
		col_shape.position = collision_offset
		var circle := CircleShape2D.new()
		circle.radius = collision_radius
		col_shape.shape = circle
		collider_body.add_child(col_shape)
		add_child(collider_body)
	fixture = Sprite2D.new()
	fixture.texture = fixture_texture
	fixture.position.y = -fixture_height
	add_child(fixture)
	if fixture_texture != null:
		var emissive := CanvasItemMaterial.new()
		emissive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		emissive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow = Sprite2D.new()
		glow.texture = preload("res://scenes/world/environment/soft_light.tres")
		glow.position = fixture.position + bulb_offset
		glow.scale = Vector2.ONE * 0.16
		glow.material = emissive
		add_child(glow)
		core = Sprite2D.new()
		core.texture = glow.texture
		core.position = glow.position
		core.scale = Vector2(0.027, 0.035)
		core.material = emissive
		add_child(core)
	lamp = PointLight2D.new()
	lamp.texture = preload("res://scenes/world/environment/soft_light.tres")
	lamp.texture_scale = radius / 128.0
	if directional_spill:
		lamp.texture = _spill_texture()
		lamp.rotation = spill_direction.angle()
	lamp.range_item_cull_mask = 3
	lamp.color = Color(1.0, 0.77, 0.43)
	lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	if Engine.is_editor_hint():
		lamp.enabled = false
		if glow != null:
			glow.visible = false
			core.visible = false
	add_child(lamp)

func exposure_at(point: Vector2) -> float:
	if illumination <= 0.0: return 0.0
	var distance := global_position.distance_to(point)
	if distance >= radius: return 0.0
	if directional_spill and (point - global_position).normalized().dot(spill_direction.normalized()) < cos(deg_to_rad(40.0)): return 0.0
	var ray := PhysicsRayQueryParameters2D.create(global_position, point, 1)
	if collider_body != null:
		ray.exclude = [collider_body.get_rid()]
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): return 0.0
	return clampf((1.0 - distance / radius) * strength * illumination, 0.0, 1.0)

func update_light(level: float, time: float) -> void:
	illumination = level
	lamp.enabled = level > 0.001
	if glow != null:
		glow.modulate = Color(1.0, 0.62, 0.22, level * 0.8)
		core.modulate = Color(1.0, 0.94, 0.65, level)
		glow.visible = level > 0.001
		core.visible = glow.visible
	lamp.energy = level * strength * (0.85 + 0.015 * sin(time * 2.3 + position.x))

func set_blackout(blackout: bool) -> void:
	lamp.visible = not blackout
	if glow != null:
		glow.visible = not blackout and illumination > 0.001
		core.visible = glow.visible

## Reusable procedural mask: forward-only spill, with smooth cosine angular fade and soft falloff.
static var _shared_spill: ImageTexture
static func _spill_texture() -> ImageTexture:
	if _shared_spill != null: return _shared_spill
	var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var max_angle_rad := deg_to_rad(40.0)
	for y in 256:
		for x in 256:
			var delta := Vector2(x - 128, y - 128)
			var dist := delta.length()
			if dist > 128.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var t := dist / 128.0
			var falloff := (1.0 - t) * (1.0 - t * 0.5)
			var angle := absf(delta.angle())
			var edge := 0.0
			if angle < max_angle_rad:
				edge = cos((angle / max_angle_rad) * (PI * 0.5))
			image.set_pixel(x, y, Color(1, 1, 1, falloff * edge))
	_shared_spill = ImageTexture.create_from_image(image)
	return _shared_spill
