class_name PlaymateArchetypeDirector
extends RefCounted

## Manages barrio playmate personality archetypes, visual tints, and nametags.
##
## Offloads preset configurations for Jun-jun, Carlo, and Maya (<150 lines).

const PlaymateSteeringNavigator = preload("res://scenes/characters/npc/components/playmate_steering_navigator.gd")

## Preset archetypes for the core Batang 90s barrio playmates.
enum Archetype {
	CUSTOM,
	JUN_JUN,
	CARLO,
	MAYA,
}

## Preset personality archetype. Setting this applies default name, color, and speeds.
var archetype: Archetype = Archetype.JUN_JUN

## Display name of the playmate shown in dialogue and floating nametags.
var playmate_name: String = "Jun-jun"

## Visual modulate tint applied to the AnimatedSprite2D to differentiate playmates.
var playmate_color: Color = Color(1.2, 0.65, 0.45, 1.0)

## Whether to render the floating retro nametag above the character.
var show_nametag: bool = true


## Applies preset color, name, and speeds to the navigator for the selected archetype.
func apply_archetype(arch: Archetype, navigator: PlaymateSteeringNavigator = null) -> void:
	archetype = arch
	match archetype:
		Archetype.JUN_JUN:
			playmate_name = "Jun-jun"
			playmate_color = Color(1.2, 0.65, 0.45, 1.0) # Terracotta Orange
			if navigator != null:
				navigator.walk_speed = 125.0
				navigator.sprint_speed = 210.0
		Archetype.CARLO:
			playmate_name = "Carlo"
			playmate_color = Color(0.55, 0.85, 1.15, 1.0) # Sky Blue / Cyan
			if navigator != null:
				navigator.walk_speed = 115.0
				navigator.sprint_speed = 195.0
		Archetype.MAYA:
			playmate_name = "Maya"
			playmate_color = Color(0.75, 1.1, 0.75, 1.0) # Fresh Mint / Lime
			if navigator != null:
				navigator.walk_speed = 105.0
				navigator.sprint_speed = 175.0
		Archetype.CUSTOM:
			pass


## Synchronizes color modulation and floating nametag display.
func sync_visuals(sprite: AnimatedSprite2D, nametag: Label) -> void:
	if sprite != null:
		sprite.modulate = playmate_color
	if nametag != null:
		nametag.text = playmate_name
		nametag.visible = show_nametag
