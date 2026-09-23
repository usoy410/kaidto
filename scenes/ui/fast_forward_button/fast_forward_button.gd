class_name FastForwardButton
extends ActionButton

## Fast-forward testing button component for Project Kaidto.
## Accelerates in-game day/night time progression by 4x to rapidly test
## lighting transitions, clock animations, and the 6:00 PM curfew alert.
##
## Built upon the modular ActionButton class to preserve consistent tactile press
## compression, elastic release bouncing, and warm active-state amber glow.

@export_group("References")
## Reference to the active DayNightCycle in the scene tree.
## Automatically resolved via scene tree group lookup if unassigned.
@export var day_night_cycle: DayNightCycle:
	set(value):
		if day_night_cycle != null and day_night_cycle.fast_forward_toggled.is_connected(_on_fast_forward_toggled):
			day_night_cycle.fast_forward_toggled.disconnect(_on_fast_forward_toggled)
		day_night_cycle = value
		if day_night_cycle != null:
			if not day_night_cycle.fast_forward_toggled.is_connected(_on_fast_forward_toggled):
				day_night_cycle.fast_forward_toggled.connect(_on_fast_forward_toggled)
			_sync_state(day_night_cycle.is_fast_forward)


@export_group("Configuration")
## When enabled, displays the [4] keyboard shortcut badge.
@export var show_keyboard_hint: bool = true:
	set(value):
		show_keyboard_hint = value
		if keyboard_hint != null:
			keyboard_hint.visible = show_keyboard_hint

## When enabled, displays the tactile '4x' speed badge on the button.
@export var show_speed_badge: bool = true:
	set(value):
		show_speed_badge = value
		if speed_badge != null:
			speed_badge.visible = show_speed_badge

## When enabled, listening for developer hotkey (default: Key 4) toggles 4x time flow.
@export var enable_hotkey: bool = true

## Keyboard keycode assigned to toggle fast-forward testing mode.
@export var hotkey_keycode: Key = KEY_4

@onready var speed_badge: Control = get_node_or_null("SpeedBadge")
@onready var speed_label: Label = get_node_or_null("SpeedBadge/SpeedLabel")
@onready var keyboard_hint: Control = get_node_or_null("KeyboardHint")
@onready var hint_label: Label = get_node_or_null("KeyboardHint/HintLabel")

func _get_speed_badge() -> Control:
	if speed_badge == null:
		speed_badge = get_node_or_null("SpeedBadge")
	return speed_badge

func _get_speed_label() -> Label:
	if speed_label == null:
		speed_label = get_node_or_null("SpeedBadge/SpeedLabel")
	return speed_label

func _get_keyboard_hint() -> Control:
	if keyboard_hint == null:
		keyboard_hint = get_node_or_null("KeyboardHint")
	return keyboard_hint


## Calibrated warm golden amber modulate when 4x fast-forward is active.
const ACTIVE_GLOW: Color = Color(1.25, 1.18, 0.88, 1.0)
const INACTIVE_TINT: Color = Color(0.85, 0.85, 0.85, 0.92)


func _ready() -> void:
	super._ready()
	active_modulate = ACTIVE_GLOW
	inactive_modulate = INACTIVE_TINT
	
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	
	if day_night_cycle == null:
		day_night_cycle = _find_day_night_cycle()
	
	if day_night_cycle != null:
		if not day_night_cycle.fast_forward_toggled.is_connected(_on_fast_forward_toggled):
			day_night_cycle.fast_forward_toggled.connect(_on_fast_forward_toggled)
		_sync_state(day_night_cycle.is_fast_forward)
	else:
		_sync_state(false)
	
	var kh := _get_keyboard_hint()
	if kh != null:
		kh.visible = show_keyboard_hint
	var sb := _get_speed_badge()
	if sb != null:
		sb.visible = show_speed_badge


func _unhandled_input(event: InputEvent) -> void:
	if not enable_hotkey or not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	
	# Key 4 on top row or numpad
	if key_event.keycode == hotkey_keycode or key_event.physical_keycode == hotkey_keycode:
		toggle()


## Toggles fast-forward mode on the DayNightCycle and triggers tactile feedback.
func toggle() -> void:
	if day_night_cycle != null:
		day_night_cycle.toggle_fast_forward()
		_sync_state(day_night_cycle.is_fast_forward)
	else:
		# Standalone fallback if DayNightCycle is absent (e.g. unit tests)
		is_active = not is_active
		_sync_state(is_active)
	bounce()

func _on_pressed() -> void:
	toggle()

func _on_fast_forward_toggled(is_fast: bool) -> void:
	_sync_state(is_fast)

## Synchronizes visual indicators with current fast-forward state.
func _sync_state(is_fast: bool) -> void:
	is_active = is_fast
	var lbl := _get_speed_label()
	if lbl != null:
		lbl.text = "4x"
		# Highlight text with bright warm amber when active
		lbl.modulate = Color(1.0, 0.95, 0.55, 1.0) if is_fast else Color(0.82, 0.78, 0.70, 0.85)

## Dynamically finds the DayNightCycle node in the scene tree.
func _find_day_night_cycle() -> DayNightCycle:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if tree != null:
		var found = tree.get_first_node_in_group("day_night_cycle")
		if found is DayNightCycle:
			return found
	return null

