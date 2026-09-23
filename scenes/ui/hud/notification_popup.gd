class_name NotificationPopup
extends Control

## Hanging wooden signboard notification popup controller for Project Kaidto HUD.
##
## Manages slide-down and retraction animations using Tween, clipping bounds,
## and title/subtitle text formatting for Curfew alerts, quest updates, and minigame notices.

## Vertical position when resting open beneath the clock frame.
const POPUP_REST_Y: float = -440.0

## Vertical position when retracted behind the clock frame.
const POPUP_RETRACTED_Y: float = -900.0

## Duration of slide down transition in seconds.
const SLIDE_DOWN_DURATION: float = 0.65

## Duration of slide up transition in seconds.
const SLIDE_UP_DURATION: float = 0.45

## Default duration to display the notification before retracting.
const DEFAULT_DISPLAY_DURATION: float = 4.0

@onready var popup: Control = %NotificationPopup if has_node("%NotificationPopup") else get_node_or_null("NotificationPopup")
@onready var title_label: Label = %NotificationTitle if has_node("%NotificationTitle") else get_node_or_null("NotificationPopup/NotificationContent/NotificationTitle")
@onready var subtitle_label: Label = %NotificationSubtitle if has_node("%NotificationSubtitle") else get_node_or_null("NotificationPopup/NotificationContent/NotificationSubtitle")

var _tween: Tween


func _ready() -> void:
	_init_positions()


func _init_positions() -> void:
	visible = false
	var p = _get_popup()
	if p != null:
		p.position.y = POPUP_RETRACTED_Y


func _get_popup() -> Control:
	if popup == null:
		popup = get_node_or_null("%NotificationPopup")
	if popup == null:
		popup = get_node_or_null("NotificationPopup")
	return popup


func _get_title() -> Label:
	if title_label == null:
		title_label = get_node_or_null("%NotificationTitle")
	return title_label


func _get_subtitle() -> Label:
	if subtitle_label == null:
		subtitle_label = get_node_or_null("%NotificationSubtitle")
	return subtitle_label


## Displays the wooden signboard sliding down from under the clock frame.
##
## [param title]: Primary heading text.
## [param subtitle]: Optional subtitle line (hidden if empty).
## [param hold_seconds]: Duration in seconds to stay open before retracting.
func display(title: String, subtitle: String = "", hold_seconds: float = DEFAULT_DISPLAY_DURATION) -> void:
	var p := _get_popup()
	var t := _get_title()
	var s := _get_subtitle()
	if p == null or t == null:
		return

	t.text = title
	if subtitle != "":
		if s != null:
			s.text = subtitle
			s.visible = true
	else:
		if s != null:
			s.text = ""
			s.visible = false

	visible = true

	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	# Slide down with authentic wooden signboard weight bounce
	_tween.tween_property(p, "position:y", POPUP_REST_Y, SLIDE_DOWN_DURATION)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Hold open for player reading
	_tween.tween_interval(hold_seconds)
	# Slide back up behind clock frame
	_tween.tween_property(p, "position:y", POPUP_RETRACTED_Y, SLIDE_UP_DURATION)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# Conceal clipper once fully retracted
	_tween.tween_callback(func() -> void:
		visible = false
	)
