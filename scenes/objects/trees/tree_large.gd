class_name TreeLarge
extends StaticBody2D

## Modular Tree prop for barrio environments.
## Features trunk-only collision and accurate Y-sort ground alignment,
## allowing characters to pass behind the foliage canopy while blocking the trunk base.

@export_group("Visuals")
## Reference to the Sprite2D displaying the tree texture.
@onready var sprite: Sprite2D = $Sprite2D

## Reference to the trunk collision shape.
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

## Reference to the trunk base LightOccluder2D for dynamic flashlight shadows.
## Placed strictly around the trunk ground contact footprint to cast natural shadows
## on the ground without cutting through or occluding elevated tree leaves.
@onready var light_occluder: LightOccluder2D = $LightOccluder2D


func _ready() -> void:
	add_to_group("trees")
	add_to_group("props")
