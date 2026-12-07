class_name PlaymateArchetypeDirector
extends RefCounted

## Manages barrio playmate personality archetypes, visual tints, and nametags.
##
## Offloads preset configurations for Jun-jun, Carlo, Maya, and Carla (<150 lines).

const PlaymateSteeringNavigator = preload("res://scenes/characters/npc/components/playmate_steering_navigator.gd")

## Preset archetypes for the core Batang 90s barrio playmates.
enum Archetype {
	CUSTOM,
	JUN_JUN,
	CARLO,
	MAYA,
	CARLA,
}

## Preset personality archetype. Setting this applies default name, color, and speeds.
var archetype: Archetype = Archetype.JUN_JUN

## Display name of the playmate shown in dialogue and floating nametags.
var playmate_name: String = "Jun-jun"

## Optional custom tint; preset artwork already has its own drawn clothing colors.
var playmate_color: Color = Color.WHITE

## Whether to render the floating retro nametag above the character.
var show_nametag: bool = false


## Applies preset color, name, and speeds to the navigator for the selected archetype.
func apply_archetype(arch: Archetype, navigator: PlaymateSteeringNavigator = null) -> void:
	archetype = arch
	match archetype:
		Archetype.JUN_JUN:
			playmate_name = "Jun-jun"
			playmate_color = Color.WHITE
			if navigator != null:
				navigator.walk_speed = 125.0
				navigator.sprint_speed = 210.0
		Archetype.CARLO:
			playmate_name = "Carlo"
			playmate_color = Color.WHITE
			if navigator != null:
				navigator.walk_speed = 115.0
				navigator.sprint_speed = 195.0
		Archetype.MAYA:
			playmate_name = "Maya"
			playmate_color = Color.WHITE
			if navigator != null:
				navigator.walk_speed = 105.0
				navigator.sprint_speed = 175.0
		Archetype.CARLA:
			playmate_name = "Carla"
			playmate_color = Color.WHITE
			if navigator != null:
				navigator.walk_speed = 120.0
				navigator.sprint_speed = 200.0
		Archetype.CUSTOM:
			pass


const CHARACTER_ART = {
	Archetype.JUN_JUN: preload("res://scenes/characters/common/junjun_crayon_sprite_frames.tres"),
	Archetype.CARLO: preload("res://scenes/characters/common/carlo_crayon_sprite_frames.tres"),
	Archetype.MAYA: preload("res://scenes/characters/common/maya_crayon_sprite_frames.tres"),
	Archetype.CARLA: preload("res://scenes/characters/common/carla_crayon_sprite_frames.tres"),
}

## Synchronizes color modulation and floating nametag display.
func sync_visuals(sprite: AnimatedSprite2D, nametag: Label) -> void:
	if sprite != null:
		if CHARACTER_ART.has(archetype) and sprite.sprite_frames != CHARACTER_ART[archetype]:
			sprite.sprite_frames = CHARACTER_ART[archetype]
			sprite.animation = &"south_idle"
		sprite.modulate = playmate_color
	if nametag != null:
		nametag.text = playmate_name
		nametag.visible = show_nametag
