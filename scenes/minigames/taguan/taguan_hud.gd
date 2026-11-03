class_name TaguanHUD
extends Control

## HUD widget displaying the authentic barrio chant subtitles, counting timer,
## and active player/hider status during Taguan (Hide & Seek) matches.
## Follows the <150 lines UI component rule with tactile feedback.

@export_group("Text Styling")
## Title label displaying the traditional chant lines.
@onready var chant_label: Label = $BannerPanel/VBoxContainer/ChantLabel

## Countdown timer display (15 down to 1).
@onready var timer_label: Label = $BannerPanel/VBoxContainer/TimerLabel

## Status indicator showing caught vs saved hiders.
@onready var status_label: Label = $SideStatus/StatusLabel

## Main wooden banner panel container.
@onready var banner_panel: PanelContainer = $BannerPanel

## Active tween for tactile pop and visibility transitions.
var _anim_tween: Tween
var _counting := false
var _message_seconds := 0.0


func _process(delta: float) -> void:
	_message_seconds = maxf(0.0, _message_seconds - delta)
	banner_panel.visible = _counting or _message_seconds > 0.0


func update_round(number: int, total: int) -> void:
	$RoundLabel.text = "Round %d/%d" % [number, total]


## Ensures child node references are resolved even before _ready fires.
func _ensure_references() -> void:
	if chant_label == null:
		chant_label = get_node_or_null("BannerPanel/VBoxContainer/ChantLabel")
	if timer_label == null:
		timer_label = get_node_or_null("BannerPanel/VBoxContainer/TimerLabel")
	if status_label == null:
		status_label = get_node_or_null("SideStatus/StatusLabel")
	if banner_panel == null:
		banner_panel = get_node_or_null("BannerPanel")


func _ready() -> void:
	_ensure_references()
	visible = false


## Displays or hides the Taguan HUD with smooth slide/fade animation.
func set_hud_visible(is_shown: bool) -> void:
	_ensure_references()
	if not is_inside_tree():
		visible = is_shown
		return

	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.kill()

	_anim_tween = create_tween().set_parallel(true)
	if _anim_tween == null:
		visible = is_shown
		return

	if is_shown:
		visible = true
		modulate.a = 0.0
		_anim_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	else:
		_anim_tween.tween_property(self, "modulate:a", 0.0, 0.15)
		_anim_tween.chain().tween_callback(func() -> void: visible = false)


## Updates the current rhythmic Taguan chant line with a tactile bounce.
func update_chant(text: String, play_bounce: bool = true) -> void:
	_message_seconds = 3.5
	if chant_label != null:
		chant_label.text = text
	if play_bounce and banner_panel != null:
		_play_bounce()


## Updates the countdown timer display.
func update_timer(seconds: int) -> void:
	if timer_label != null:
		timer_label.text = str(seconds) if seconds > 0 else ""
		timer_label.visible = seconds > 0
	_counting = seconds > 0


## Updates the status line (e.g. "Nakatago: 3 | Ligtas: 0 | Huli: 0").
func update_status(text: String) -> void:
	if status_label != null:
		status_label.text = text


## Keep the player's own role and safety state separate from transient announcements.
func update_guidance(text: String) -> void:
	var label := get_node_or_null("BannerPanel/VBoxContainer/GuidanceLabel") as Label
	if label != null:
		if label.text != text: _message_seconds = 5.0
		label.text = text
		label.visible = not text.is_empty()


## Sets closed eyes indicator status during counting phase when player is seeker.
func set_closed_eyes_mode(is_closed: bool) -> void:
	if is_closed:
		update_chant("NAKAPIKIT ANG MATA — Bawal sumilip!")


## Displays the round resolution banner.
func show_round_result(winner_text: String) -> void:
	_counting = false
	_message_seconds = 5.0
	if chant_label != null:
		chant_label.text = winner_text
	if timer_label != null:
		timer_label.text = "TAPOS NA!"
		timer_label.show()
	_play_bounce()


## Plays a punchy elastic bounce on the banner panel.
func _play_bounce() -> void:
	_ensure_references()
	if not is_inside_tree() or banner_panel == null:
		return
	var bounce := create_tween()
	if bounce == null:
		return
	bounce.tween_property(banner_panel, "scale", Vector2(1.04, 1.04), 0.08)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bounce.tween_property(banner_panel, "scale", Vector2.ONE, 0.12)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
