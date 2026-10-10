class_name RockProp
extends StaticBody2D

## Modular Rock obstacle for barrio village maps.
## Features ground-aligned collision and Y-sorting to allow natural depth layering.

@export_group("Visuals")
## Reference to the Sprite2D displaying the rock texture.
@onready var sprite: Sprite2D = $Sprite2D

## Reference to the rock collision shape.
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

## Reference to the rock base LightOccluder2D for dynamic flashlight shadows.
@onready var light_occluder: LightOccluder2D = $LightOccluder2D


func _ready() -> void:
	add_to_group("rocks")
	add_to_group("props")
