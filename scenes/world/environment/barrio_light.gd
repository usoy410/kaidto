class_name BarrioLight
extends Node2D

## A fixed light's gameplay footprint is stable; visible flicker is cosmetic only.
@export var radius := 180.0
@export var strength := 1.0
@export var fixture_height := 44.0
@export var fixture_texture: Texture2D
var illumination := 0.0
var lamp: PointLight2D
var fixture: Sprite2D

func _ready() -> void:
	add_to_group("barrio_lights")
	fixture = Sprite2D.new()
	fixture.texture = fixture_texture
	fixture.position.y = -fixture_height
	add_child(fixture)
	lamp = PointLight2D.new()
	lamp.texture = preload("res://scenes/world/environment/soft_light.tres")
	lamp.texture_scale = radius / 128.0
	lamp.range_item_cull_mask = 3
	lamp.color = Color(1.0, 0.77, 0.43)
	lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	add_child(lamp)

func exposure_at(point: Vector2) -> float:
	if illumination <= 0.0: return 0.0
	var distance := global_position.distance_to(point)
	if distance >= radius: return 0.0
	var ray := PhysicsRayQueryParameters2D.create(global_position, point, 1)
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty(): return 0.0
	return clampf((1.0 - distance / radius) * strength * illumination, 0.0, 1.0)

func update_light(level: float, time: float) -> void:
	illumination = level
	lamp.enabled = level > 0.001
	lamp.energy = level * strength * (0.85 + 0.015 * sin(time * 2.3 + position.x))
