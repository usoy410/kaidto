class_name AnalogClock
extends Control

## Analog Clock widget for Project Kaidto featuring a rotatable hand over a 24h Sun/Moon dial
## and cozy parchment time, day, and atmospheric period text display.

## Base angle (in degrees) of the hand pointer in the clock_hand.png source sprite.
## Measured from hub center (274.7, 272.9) towards the pointer tip (225, 469).
const HAND_REST_ANGLE_DEG: float = 103.5

## When true, uses 24-hour dial rotation matching the Sun (day/left) and Moon (night/right) artwork.
## When false, behaves like a standard 12-hour wall clock hand.
@export var use_24_hour_dial: bool = true

@onready var clock_frame: TextureRect = %ClockFrame
@onready var clock_hand: TextureRect = %ClockHand
@onready var clock_label: Label = %ClockLabel
@onready var day_label: Label = %DayLabel
@onready var period_badge: Label = %PeriodBadge

## Rotates the analog clock hand to point at the current time.
##
## In 24h dial mode:
## - 06:00 (Dawn) points South (90°, bottom rope tie) entering the daylight/sun side.
## - 12:00 (Noon) points West (180°, left rope tie) directly at the bright Sun.
## - 18:00 (Curfew) points North (270°, top rope tie) entering the night/moon side.
## - 00:00 (Midnight) points East (0°, right rope tie) directly at the Crescent Moon.
func update_hand(hour: float) -> void:
	if clock_hand == null:
		clock_hand = get_node_or_null("%ClockHand")
	if clock_hand == null:
		return
	
	var target_deg: float
	if use_24_hour_dial:
		target_deg = (fmod(hour, 24.0) / 24.0) * 360.0
	else:
		target_deg = (fmod(hour, 12.0) / 12.0) * 360.0 - 90.0
	
	clock_hand.rotation_degrees = target_deg - HAND_REST_ANGLE_DEG

## Updates time, day, and period badge labels.
func set_time_display(time_str: String, day_str: String, period_str: String, period_color: Color) -> void:
	if clock_label == null:
		clock_label = get_node_or_null("%ClockLabel")
	if day_label == null:
		day_label = get_node_or_null("%DayLabel")
	if period_badge == null:
		period_badge = get_node_or_null("%PeriodBadge")
	
	if clock_label != null:
		clock_label.text = time_str
	if day_label != null:
		day_label.text = day_str
	if period_badge != null:
		period_badge.text = period_str
		period_badge.modulate = period_color
