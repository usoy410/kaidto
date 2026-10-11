class_name PlayerAnimator
extends RefCounted

## Manages 8-way directional animation playback and sprint speed scaling for Player.
##
## Offloads SpriteFrames lookup, Direction8 naming conventions, and fallback resolution
## from the kinematics code (<150 lines).

const FacingDirection = Direction8.FacingDirection

## Reference to the target AnimatedSprite2D.
var animated_sprite: AnimatedSprite2D


## Initializes the animator with the target AnimatedSprite2D instance.
func setup(sprite_node: AnimatedSprite2D) -> void:
	animated_sprite = sprite_node


## Plays appropriate 8-way walk/idle animation and scales playback speed when sprinting.
func update_animation(direction: FacingDirection, is_moving: bool, is_running: bool, base_speed: float, sprint_speed: float) -> void:
	if animated_sprite == null:
		return

	var target_animation := resolve_animation_name(direction, is_moving)
	if target_animation != "" and animated_sprite.animation != target_animation:
		animated_sprite.play(target_animation)

	if is_moving and is_running and base_speed > 0.0:
		animated_sprite.speed_scale = sprint_speed / base_speed
	else:
		animated_sprite.speed_scale = 1.0


## Resolves available animation name in SpriteFrames using Direction8 conventions and fallbacks.
func resolve_animation_name(direction: FacingDirection, is_moving: bool) -> String:
	if animated_sprite == null:
		return ""

	var frames: SpriteFrames = animated_sprite.sprite_frames
	if frames == null:
		return ""

	var primary_prefix := Direction8.get_direction_prefix(direction)
	var alt_prefix := Direction8.get_alternate_prefix(direction)
	var suffix := "_walk" if is_moving else "_idle"

	if _has_valid_animation(frames, primary_prefix + suffix):
		return primary_prefix + suffix

	if alt_prefix != "" and _has_valid_animation(frames, alt_prefix + suffix):
		return alt_prefix + suffix

	if is_moving:
		var cardinal_prefix := Direction8.get_cardinal_fallback_prefix(direction)
		if _has_valid_animation(frames, cardinal_prefix + "_walk"):
			return cardinal_prefix + "_walk"
		if _has_valid_animation(frames, primary_prefix + "_idle"):
			return primary_prefix + "_idle"
		if alt_prefix != "" and _has_valid_animation(frames, alt_prefix + "_idle"):
			return alt_prefix + "_idle"
	else:
		var cardinal_prefix := Direction8.get_cardinal_fallback_prefix(direction)
		if _has_valid_animation(frames, cardinal_prefix + "_idle"):
			return cardinal_prefix + "_idle"

	return ""


func _has_valid_animation(frames: SpriteFrames, anim_name: String) -> bool:
	return frames.has_animation(anim_name) and frames.get_frame_count(anim_name) > 0
