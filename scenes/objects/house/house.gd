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

## Reference to the LightOccluder2D node casting dynamic flashlight shadows behind the house.
@onready var light_occluder: LightOccluder2D = $LightOccluder2D
