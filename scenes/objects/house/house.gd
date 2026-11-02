@tool
class_name House
extends StaticBody2D

## Modular House entity for barrio village environments.
## Provides ground foundation collisions while allowing players to walk behind
## the roof structure with automatic Y-sorting depth order.
## Integrated with PropOcclusionArea2D to smoothly fade roof and wall opacity
## when characters walk behind the house.
##
## Pivot / Origin (0, 0) is aligned to the bottom center of the foundation
## where the house rests on the ground.

@export_group("Visuals")
## Reference to the Sprite2D displaying the house texture.
var sprite: Sprite2D:
	get:
		if _sprite == null:
			_sprite = get_node_or_null("Sprite2D") as Sprite2D
		return _sprite
	set(value):
		_sprite = value

var _sprite: Sprite2D

## Reference to the foundation collision shape.
var collision_shape: CollisionShape2D:
	get:
		if _collision_shape == null:
			_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
		return _collision_shape
	set(value):
		_collision_shape = value

var _collision_shape: CollisionShape2D

var light_occluder: LightOccluder2D:
	get:
		if _light_occluder == null:
			_light_occluder = get_node_or_null("LightOccluder2D") as LightOccluder2D
		return _light_occluder
	set(value):
		_light_occluder = value

var _light_occluder: LightOccluder2D

## Reference to the upper roof and wall occlusion trigger area.
var occlusion_area: PropOcclusionArea2D:
	get:
		if _occlusion_area == null:
			_occlusion_area = _find_occlusion_area()
		return _occlusion_area
	set(value):
		_occlusion_area = value

var _occlusion_area: PropOcclusionArea2D

## Offset from foundation pivot to front door / entryway threshold.
@export var door_offset: Vector2 = Vector2(0.0, 36.0)

## Designated playmate owner or resident of this house.
@export var house_owner: String = ""


func _ready() -> void:
	add_to_group("houses")
	add_to_group("props")
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _collision_shape == null:
		_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _light_occluder == null:
		_light_occluder = get_node_or_null("LightOccluder2D") as LightOccluder2D
	if _occlusion_area == null:
		_occlusion_area = _find_occlusion_area()


## Returns the world coordinates of the house's front door threshold.
func get_front_door_position() -> Vector2:
	return global_position + door_offset


## Resolves the child PropOcclusionArea2D component.
func _find_occlusion_area() -> PropOcclusionArea2D:
	if has_node("PropOcclusionArea2D"):
		return get_node("PropOcclusionArea2D") as PropOcclusionArea2D
	for child in get_children():
		if child is PropOcclusionArea2D:
			return child
	return null


## Smoothly animates the house sprite opacity (delegating to occlusion_area or fallback tween).
func _animate_opacity(target_alpha: float) -> void:
	if occlusion_area != null:
		occlusion_area._animate_opacity(target_alpha)
	elif sprite != null and is_inside_tree():
		var tween := create_tween()
		tween.tween_property(sprite, "modulate:a", target_alpha, 0.15)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_OUT)
	elif sprite != null:
		sprite.modulate.a = target_alpha
