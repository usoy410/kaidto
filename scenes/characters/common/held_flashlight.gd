class_name HeldFlashlight
extends Node2D

## Mount the prop at the torso so the lens and beam share one origin.
const ART = preload("res://assets/sprites/characters/common/crayon/handheld_flashlight_v001.png")
var actor: Node2D
var body: AnimatedSprite2D
var lamp: PointLight2D
var prop: Sprite2D

func _ready() -> void:
	actor = get_parent()
	body = actor.get_node("AnimatedSprite2D")
	lamp = actor.get_node("flashlight") if actor is Player else actor.get_node("SeekerVisionCone/Flashlight")
	prop = Sprite2D.new()
	prop.texture = ART
	prop.offset = Vector2(6, 0)
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(prop)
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
	position = Vector2(19 if facing == "north" else 0, -16 if animation.contains("crouch") else -23)
	rotation = actor.flashlight_ctrl.current_angle if actor is Player else actor.vision_cone.facing_angle
	show_behind_parent = facing == "north"
	lamp.position = lamp.get_parent().to_local(to_global(Vector2(18, 0)))

func _process(_delta: float) -> void:
	if not GraphicsProfile.animate(actor):
		visible = false
		return
	sync_pose()
