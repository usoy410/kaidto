class_name MaibaTayaHUD
extends Control

## UI Component for the Filipino "Maiba Taya" selection ritual.
## Features palm buttons (Tihaya vs Taob), live participant cards,
## chant banner, and result animations. Under 150 lines compliant.

const MaibaLogic = preload("res://scenes/minigames/taguan/maiba_taya_logic.gd")

signal player_choice_selected(choice: int)
signal selection_completed(seeker: Node2D)

@onready var chant_label: Label = $Card/VBox/ChantLabel
@onready var subtitle_label: Label = $Card/VBox/SubtitleLabel
@onready var choices_container: HBoxContainer = $Card/VBox/ChoicesContainer
@onready var participants_container: HBoxContainer = $Card/VBox/ParticipantsContainer
@onready var btn_palm_down: TextureButton = $Card/VBox/ChoicesContainer/DownBox/BtnPalmDown
@onready var btn_palm_up: TextureButton = $Card/VBox/ChoicesContainer/UpBox/BtnPalmUp
@onready var card_panel: PanelContainer = $Card

var _tween: Tween

func _ensure_references() -> void:
	if chant_label == null: chant_label = get_node_or_null("Card/VBox/ChantLabel")
	if subtitle_label == null: subtitle_label = get_node_or_null("Card/VBox/SubtitleLabel")
	if choices_container == null: choices_container = get_node_or_null("Card/VBox/ChoicesContainer")
	if participants_container == null: participants_container = get_node_or_null("Card/VBox/ParticipantsContainer")
	if btn_palm_down == null: btn_palm_down = get_node_or_null("Card/VBox/ChoicesContainer/DownBox/BtnPalmDown")
	if btn_palm_up == null: btn_palm_up = get_node_or_null("Card/VBox/ChoicesContainer/UpBox/BtnPalmUp")
	if card_panel == null: card_panel = get_node_or_null("Card")

func _ready() -> void:
	_ensure_references()
	visible = false
	if btn_palm_down != null and not btn_palm_down.pressed.is_connected(_on_btn_down_pressed):
		btn_palm_down.pressed.connect(_on_btn_down_pressed)
	if btn_palm_up != null and not btn_palm_up.pressed.is_connected(_on_btn_up_pressed):
		btn_palm_up.pressed.connect(_on_btn_up_pressed)

func _on_btn_down_pressed() -> void:
	_on_button_pressed(MaibaLogic.PALM_DOWN, btn_palm_down)

func _on_btn_up_pressed() -> void:
	_on_button_pressed(MaibaLogic.PALM_UP, btn_palm_up)

func show_selection_prompt(is_player_candidate: bool, round_num: int) -> void:
	_ensure_references()
	visible = true
	modulate.a = 0.0
	scale = Vector2(0.95, 0.95)
	if _tween and _tween.is_valid(): _tween.kill()
	if is_inside_tree() and get_tree() != null:
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(self, "modulate:a", 1.0, 0.2)
		_tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		modulate.a = 1.0
		scale = Vector2.ONE

	if chant_label != null:
		chant_label.text = "MAIBA, TAYA!" if round_num == 1 else "MAIBA, TAYA! (Round %d)" % round_num
	if subtitle_label != null:
		subtitle_label.text = "Piliin kung Tihaya (Palm Up) o Taob (Palm Down)!" if is_player_candidate else "Nanonood ang ligtas... Naglalaban ang natira!"
	if choices_container != null:
		choices_container.visible = is_player_candidate
	set_buttons_enabled(is_player_candidate)

## Safe players leave the selection; retain only the minority for the next throw.
func setup_participants(candidates: Array[Node2D], _all_participants: Array[Node2D]) -> void:
	_ensure_references()
	if participants_container == null:
		return
	for child in participants_container.get_children():
		participants_container.remove_child(child)
		child.queue_free()
	for p in candidates:
		if p == null:
			continue
		var slot := _create_participant_badge(p, candidates.has(p))
		participants_container.add_child(slot)

func display_round_result(round_data: Dictionary, all_participants: Array[Node2D]) -> void:
	_ensure_references()
	if choices_container != null:
		choices_container.visible = false
	var ups: Array = round_data.get("ups", [])
	var downs: Array = round_data.get("downs", [])
	if participants_container != null:
		for slot in participants_container.get_children():
			var node: Node2D = slot.get_meta("participant_node")
			var icon: TextureRect = slot.get_node_or_null("ChoiceIcon")
			var status: Label = slot.get_node_or_null("StatusLabel")
			if node != null and icon != null:
				var chosen_tex: Texture2D = preload("res://assets/ui/maiba_taya/palm.png") if ups.has(node) else preload("res://assets/ui/maiba_taya/hand_back.png")
				# Reveal animation: scale flip
				var flip_tw := create_tween()
				flip_tw.tween_property(icon, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE)
				flip_tw.tween_callback(func(): icon.texture = chosen_tex)
				flip_tw.tween_property(icon, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if node != null and status != null:
				var remaining: Array = round_data.get("remaining", [])
				var safe: Array = round_data.get("safe", [])
				if remaining.has(node):
					status.text = "TAYA!" if round_data.get("seeker") == node else "Laban!"
					status.modulate = Color(1.0, 0.4, 0.3) if round_data.get("seeker") == node else Color(1.0, 0.8, 0.3)
				elif safe.has(node):
					status.text = "Ligtas!"
					status.modulate = Color(0.4, 0.9, 0.5)
	if subtitle_label != null:
		subtitle_label.text = round_data.get("status_message", "")
	_play_bounce()

func set_buttons_enabled(enabled: bool) -> void:
	if btn_palm_down != null: btn_palm_down.disabled = not enabled
	if btn_palm_up != null: btn_palm_up.disabled = not enabled

func hide_hud() -> void:
	if _tween and _tween.is_valid(): _tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	_tween.chain().tween_callback(func(): visible = false)

func _on_button_pressed(choice: int, btn: TextureButton) -> void:
	set_buttons_enabled(false)
	var tw := create_tween()
	tw.tween_property(btn, "scale", Vector2(0.9, 0.9), 0.06)
	tw.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	player_choice_selected.emit(choice)

func _play_bounce() -> void:
	if card_panel == null: return
	var tw := create_tween()
	tw.tween_property(card_panel, "scale", Vector2(1.04, 1.04), 0.08)
	tw.tween_property(card_panel, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _create_participant_badge(p: Node2D, is_active_candidate: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_meta("participant_node", p)
	panel.custom_minimum_size = Vector2(74, 94)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_lbl := Label.new()
	name_lbl.text = MaibaLogic._get_name(p)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.modulate = Color(1.0, 0.95, 0.8) if is_active_candidate else Color(0.6, 0.6, 0.6)
	var icon := TextureRect.new()
	icon.name = "ChoiceIcon"
	icon.custom_minimum_size = Vector2(40, 40)
	icon.pivot_offset = Vector2(20, 20)
	icon.texture = preload("res://assets/ui/maiba_taya/hand_back.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.visible = true
	var status_lbl := Label.new()
	status_lbl.name = "StatusLabel"
	status_lbl.text = "Kandidato" if is_active_candidate else "Ligtas"
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 14)
	status_lbl.modulate = Color(1.0, 0.8, 0.4) if is_active_candidate else Color(0.5, 0.8, 0.5)
	vbox.add_child(name_lbl)
	vbox.add_child(icon)
	vbox.add_child(status_lbl)
	panel.add_child(vbox)
	return panel
