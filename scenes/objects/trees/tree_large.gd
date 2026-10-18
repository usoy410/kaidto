class_name TreeLarge
extends StaticBody2D

## Modular Tree prop for barrio environments.
## Features trunk-only collision and accurate Y-sort ground alignment,
## allowing characters to pass behind the foliage canopy while blocking the trunk base.
## Integrated with PropOcclusionArea2D to smoothly fade canopy opacity when characters
## walk behind the upper leaves.

@export_group("Visuals")
## Reference to the Sprite2D displaying the tree texture.
var sprite: Sprite2D:
	get:
		if _sprite == null:
			_sprite = get_node_or_null("Sprite2D") as Sprite2D
		return _sprite
	set(value):
		_sprite = value

var _sprite: Sprite2D

## Reference to the trunk collision shape.
var collision_shape: CollisionShape2D:
	get:
		if _collision_shape == null:
			_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
		return _collision_shape
	set(value):
		_collision_shape = value

var _collision_shape: CollisionShape2D

## Reference to the trunk base LightOccluder2D for dynamic flashlight shadows.
## Placed strictly around the trunk ground contact footprint to cast natural shadows
## on the ground without cutting through or occluding elevated tree leaves.
var light_occluder: LightOccluder2D:
	get:
		if _light_occluder == null:
			_light_occluder = get_node_or_null("LightOccluder2D") as LightOccluder2D
		return _light_occluder
	set(value):
		_light_occluder = value

var _light_occluder: LightOccluder2D

## Reference to the upper canopy occlusion trigger area.
var occlusion_area: PropOcclusionArea2D:
	get:
		if _occlusion_area == null:
			_occlusion_area = _find_occlusion_area()
		return _occlusion_area
	set(value):
		_occlusion_area = value

var _occlusion_area: PropOcclusionArea2D


func _ready() -> void:
	add_to_group("trees")
	add_to_group("props")
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _collision_shape == null:
		_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _light_occluder == null:
		_light_occluder = get_node_or_null("LightOccluder2D") as LightOccluder2D
	if _occlusion_area == null:
		_occlusion_area = _find_occlusion_area()


## Resolves the child PropOcclusionArea2D component.
func _find_occlusion_area() -> PropOcclusionArea2D:
	if has_node("PropOcclusionArea2D"):
		return get_node("PropOcclusionArea2D") as PropOcclusionArea2D
	for child in get_children():
		if child is PropOcclusionArea2D:
			return child
	return null


## Smoothly animates the tree sprite opacity (delegating to occlusion_area or fallback tween).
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
