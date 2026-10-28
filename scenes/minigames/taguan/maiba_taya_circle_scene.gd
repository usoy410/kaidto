class_name MaibaTayaCircleScene
extends Control

## Dedicated circle ritual scene for Filipino "Maiba, Taya!".
## Displays participating player and NPC hands arranged in a circle pointing inwards,
## starting at hand_back, flipping on reveal to either hand_back or palm,
## and retaining only the unique minority until 1 seeker remains.
## Conforms strictly to <150 lines and global motion standards.

const MaibaLogic = preload("res://scenes/minigames/taguan/maiba_taya_logic.gd")
const TEX_HAND_BACK: Texture2D = preload("res://assets/ui/maiba_taya/hand_back.png")
const TEX_PALM: Texture2D = preload("res://assets/ui/maiba_taya/palm.png")

signal player_choice_selected(choice: int)
signal ritual_completed(seeker: Node2D)

@export var circle_radius: float = 145.0
@export var hand_display_size: Vector2 = Vector2(68, 68)

@onready var hands_pivot: Control = $CircleCenter/HandsPivot
@onready var chant_label: Label = $CircleCenter/CenterVBox/ChantLabel
@onready var subtitle_label: Label = $CircleCenter/CenterVBox/SubtitleLabel
@onready var choices_bar: HBoxContainer = $BottomBar/ChoicesContainer
@onready var btn_palm_down: TextureButton = $BottomBar/ChoicesContainer/DownBox/BtnPalmDown
@onready var btn_palm_up: TextureButton = $BottomBar/ChoicesContainer/UpBox/BtnPalmUp

var _tween: Tween

func _ensure_references() -> void:
	if hands_pivot == null: hands_pivot = get_node_or_null("CircleCenter/HandsPivot")
	if chant_label == null: chant_label = get_node_or_null("CircleCenter/CenterVBox/ChantLabel")
	if subtitle_label == null: subtitle_label = get_node_or_null("CircleCenter/CenterVBox/SubtitleLabel")
	if choices_bar == null: choices_bar = get_node_or_null("BottomBar/ChoicesContainer")
	if btn_palm_down == null: btn_palm_down = get_node_or_null("BottomBar/ChoicesContainer/DownBox/BtnPalmDown")
	if btn_palm_up == null: btn_palm_up = get_node_or_null("BottomBar/ChoicesContainer/UpBox/BtnPalmUp")

func _ready() -> void:
	_ensure_references()
	visible = false
	if btn_palm_down and not btn_palm_down.pressed.is_connected(_on_btn_down_pressed):
		btn_palm_down.pressed.connect(_on_btn_down_pressed)
	if btn_palm_up and not btn_palm_up.pressed.is_connected(_on_btn_up_pressed):
		btn_palm_up.pressed.connect(_on_btn_up_pressed)

func _on_btn_down_pressed() -> void: _handle_button_click(MaibaLogic.PALM_DOWN, btn_palm_down)
func _on_btn_up_pressed() -> void: _handle_button_click(MaibaLogic.PALM_UP, btn_palm_up)

func show_selection_prompt(is_player_candidate: bool, round_num: int) -> void:
	_ensure_references()
	visible = true
	modulate.a = 0.0; scale = Vector2(0.96, 0.96)
	if _tween and _tween.is_valid(): _tween.kill()
	if is_inside_tree() and get_tree() != null:
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(self, "modulate:a", 1.0, 0.22)
		_tween.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		modulate.a = 1.0; scale = Vector2.ONE

	if chant_label: chant_label.text = "MAIBA, TAYA!" if round_num == 1 else "MAIBA, TAYA!\n(Round %d)" % round_num
	if subtitle_label: subtitle_label.text = "Taob o Tihaya?" if is_player_candidate else "Ligtas ka na!\nNaglalaban ang natira..."
	if choices_bar: choices_bar.visible = is_player_candidate
	set_buttons_enabled(is_player_candidate)

## Only remaining candidates take part in the next throw; safe players leave the circle.
func setup_participants(candidates: Array[Node2D], _all_participants: Array[Node2D]) -> void:
	_ensure_references()
	if hands_pivot == null: return
	for child in hands_pivot.get_children():
		hands_pivot.remove_child(child)
		child.queue_free()

	var total := candidates.size()
	for i in range(total):
		var p: Node2D = candidates[i]
		if p == null: continue
		var is_candidate: bool = candidates.has(p)
		var angle: float = (float(i) / float(total)) * TAU - (PI * 0.5)
		var slot := _create_hand_node(p, is_candidate, angle)
		hands_pivot.add_child(slot)

func display_round_result(round_data: Dictionary, all_participants: Array[Node2D]) -> void:
	_ensure_references()
	if choices_bar != null: choices_bar.visible = false
	var ups: Array = round_data.get("ups", [])
	var downs: Array = round_data.get("downs", [])
	var remaining: Array = round_data.get("remaining", [])
	var safe: Array = round_data.get("safe", [])

	if hands_pivot != null:
		for slot in hands_pivot.get_children():
			var node: Node2D = slot.get_meta("participant_node")
			var hand_sprite: TextureRect = slot.get_node_or_null("HandIcon")
			var name_tag: Label = slot.get_node_or_null("NameTag")
			if node != null and hand_sprite != null:
				var chosen_tex := TEX_PALM if ups.has(node) else TEX_HAND_BACK
				var flip_tw := create_tween()
				flip_tw.tween_property(hand_sprite, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE)
				flip_tw.tween_callback(func(): hand_sprite.texture = chosen_tex)
				flip_tw.tween_property(hand_sprite, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				if remaining.has(node):
					var is_seeker: bool = round_data.get("seeker") == node
					name_tag.text = ("%s (TAYA!)" if is_seeker else "%s (Laban!)") % MaibaLogic._get_name(node)
					name_tag.modulate = Color(1.0, 0.35, 0.25) if is_seeker else Color(1.0, 0.85, 0.4)
				elif safe.has(node):
					name_tag.text = "%s (Ligtas!)" % MaibaLogic._get_name(node)
					name_tag.modulate = Color(0.45, 0.9, 0.55)
					create_tween().tween_property(slot, "modulate:a", 0.45, 0.3)
	if subtitle_label: subtitle_label.text = round_data.get("status_message", "")

func set_buttons_enabled(enabled: bool) -> void:
	if btn_palm_down: btn_palm_down.disabled = not enabled
	if btn_palm_up: btn_palm_up.disabled = not enabled

func hide_hud() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	_tween.chain().tween_callback(func(): visible = false)

func _handle_button_click(choice: int, btn: TextureButton) -> void:
	set_buttons_enabled(false)
	var tw := create_tween()
	tw.tween_property(btn, "scale", Vector2(0.9, 0.9), 0.06)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	player_choice_selected.emit(choice)

func _create_hand_node(p: Node2D, is_candidate: bool, angle: float) -> Control:
	var container := Control.new()
	container.set_meta("participant_node", p); container.set_meta("hand_angle", angle)
	container.position = Vector2(cos(angle), sin(angle)) * circle_radius
	container.modulate.a = 1.0 if is_candidate else 0.45

	var hand := TextureRect.new()
	hand.name = "HandIcon"; hand.custom_minimum_size = hand_display_size; hand.size = hand_display_size
	hand.position = -hand_display_size * 0.5; hand.pivot_offset = hand_display_size * 0.5
	hand.texture = TEX_HAND_BACK; hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Rotate fingers inward towards circle center so participants point hands at each other
	hand.rotation = angle - (PI * 0.5)

	var label := Label.new()
	label.name = "NameTag"; label.text = MaibaLogic._get_name(p)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.modulate = Color(1.0, 0.95, 0.85) if is_candidate else Color(0.65, 0.65, 0.65)
	label.custom_minimum_size = Vector2(110, 18); label.size = Vector2(110, 18)
	# Position nametag outward along wrist radius to keep center chant uncrowded
	label.position = Vector2(cos(angle), sin(angle)) * 52.0 - Vector2(55, 9)

	container.add_child(hand); container.add_child(label)
	return container
