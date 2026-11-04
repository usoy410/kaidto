class_name HeldFlashlight
extends Node2D

## A reusable prop and a small crop of the existing hand avoid duplicating character sheets.
const ART = preload("res://assets/sprites/characters/common/crayon/handheld_flashlight_v001.png")
var actor: Node2D
var body: AnimatedSprite2D
var lamp: PointLight2D
var prop: Sprite2D
var grip: Sprite2D
var hand_texture := AtlasTexture.new()

func _ready() -> void:
	actor = get_parent()
	body = actor.get_node("AnimatedSprite2D")
	lamp = actor.get_node("flashlight") if actor is Player else actor.get_node("SeekerVisionCone/Flashlight")
	prop = Sprite2D.new()
	prop.texture = ART
	prop.offset = Vector2(6, 0)
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(prop)
	grip = Sprite2D.new()
	grip.texture = hand_texture
	add_child(grip)
	if actor is Player:
		actor.flashlight_toggled.connect(_on_player_light_changed)
		actor.flashlight_equipped_changed.connect(_on_player_light_changed)
	sync_pose()

## Power changes must hide the prop immediately, even between animation frames.
func _on_player_light_changed(_value: bool) -> void:
	sync_pose()

## Follow the rendered cardinal pose, while the lamp still aims in all eight directions.
func sync_pose() -> void:
	if body == null or lamp == null: return
	visible = actor.is_flashlight_on() if actor is Player else (lamp.enabled and lamp.is_visible_in_tree())
	if not visible: return
	var animation := String(body.animation)
	var facing := animation.get_slice("_", 0)
	var crouched := animation.contains("crouch")
	var hand := Vector2(18, -23)
	match facing:
		"west": hand = Vector2(4, -23)
		"east": hand = Vector2(-5, -23)
		"north": hand = Vector2(18, -24)
	if crouched:
		hand.y += 7 if facing in ["south", "north"] else 13
		if facing == "east": hand.x = 0
		if facing == "west": hand.x = -3
		if facing == "north": hand.x = 22
	if animation.contains("walk"):
		var step := 1.0 if body.frame == 1 else (-1.0 if body.frame == 3 else 0.0)
		hand += Vector2(step * 2.0, -absf(step))
	position = hand
	rotation = actor.flashlight_ctrl.current_angle if actor is Player else actor.vision_cone.facing_angle
	show_behind_parent = facing == "north"
	# Put the original hand pixels over the handle, retaining the character's skin tone.
	var texture = body.sprite_frames.get_frame_texture(body.animation, body.frame)
	hand_texture.atlas = texture
	hand_texture.region = Rect2(hand - body.position - body.offset + Vector2(64, 64) - Vector2(3, 3), Vector2(6, 6))
	grip.rotation = -rotation
	grip.visible = facing != "north"
	lamp.position = lamp.get_parent().to_local(to_global(Vector2(18, 0)))

func _process(_delta: float) -> void:
	if not GraphicsProfile.animate(actor):
		visible = false
		return
	sync_pose()
