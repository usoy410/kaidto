class_name House
extends StaticBody2D

## Modular House entity for barrio village environments.
## Provides ground foundation collisions while allowing players to walk behind
## the roof structure with automatic Y-sorting depth order.
##
## Pivot / Origin (0, 0) is aligned to the bottom center of the foundation
## where the house rests on the ground.

@export_group("Visuals")
## Reference to the Sprite2D displaying the house texture.
@onready var sprite: Sprite2D = $Sprite2D

## Reference to the foundation collision shape.
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

@onready var light_occluder: LightOccluder2D = $LightOccluder2D

## Offset from foundation pivot to front door / entryway threshold.
@export var door_offset: Vector2 = Vector2(0.0, 36.0)

## Designated playmate owner or resident of this house.
@export var house_owner: String = ""


func _ready() -> void:
	add_to_group("houses")
	add_to_group("props")


## Returns the world coordinates of the house's front door threshold.
func get_front_door_position() -> Vector2:
	return global_position + door_offset
