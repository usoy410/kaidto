class_name ActionButtons
extends Control

## Ergonomic HUD cluster coordinating Flashlight, Run, and Interact buttons.
## Anchored to the bottom-right corner of the screen for thumb-friendly mobile
## and intuitive desktop play. Synchronizes state bidirectionally with the Player controller.

## Emitted when the user taps or clicks the flashlight button.
signal flashlight_pressed()

## Emitted when the user taps or clicks the run / sprint button.
signal run_pressed()

## Emitted when the user taps or clicks the interact button.
signal interact_pressed()

@export_group("References")
## Player instance to control and listen to. Auto-discovered if null.
@export var player: Player:
	set(value):
		if player != value:
			player = value
			if is_inside_tree():
				_connect_player()

@export_group("Configuration")
## Whether to show keyboard shortcut badges (F, SHIFT, E) on the buttons.
@export var show_keyboard_hints: bool = true:
	set(value):
		show_keyboard_hints = value
		if keyboard_hints != null:
			keyboard_hints.visible = show_keyboard_hints

## Flashlight action button instance.
@onready var flashlight_button: ActionButton = get_node_or_null("FlashlightButton") as ActionButton

## Run / sprint action button instance.
@onready var run_button: ActionButton = get_node_or_null("RunButton") as ActionButton

## Interact action button instance.
@onready var interact_button: ActionButton = get_node_or_null("InteractButton") as ActionButton

## Container holding keyboard shortcut badges.
@onready var keyboard_hints: Control = get_node_or_null("KeyboardHints") as Control


func _ready() -> void:
	if keyboard_hints != null:
		keyboard_hints.visible = show_keyboard_hints
	_setup_button_events()
	_connect_player()


func _setup_button_events() -> void:
	if flashlight_button != null and not flashlight_button.pressed.is_connected(_on_flashlight_pressed):
		flashlight_button.pressed.connect(_on_flashlight_pressed)
	if run_button != null and not run_button.pressed.is_connected(_on_run_pressed):
		run_button.pressed.connect(_on_run_pressed)
	if interact_button != null and not interact_button.pressed.is_connected(_on_interact_pressed):
		interact_button.pressed.connect(_on_interact_pressed)


func _connect_player() -> void:
	if player == null:
		player = _find_player()
	if player != null:
		if not player.flashlight_toggled.is_connected(_on_player_flashlight_toggled):
			player.flashlight_toggled.connect(_on_player_flashlight_toggled)
		if not player.running_mode_toggled.is_connected(_on_player_running_toggled):
			player.running_mode_toggled.connect(_on_player_running_toggled)
		if not player.interacted.is_connected(_on_player_interacted):
			player.interacted.connect(_on_player_interacted)
		if flashlight_button != null:
			flashlight_button.is_active = player.flashlight_on
		if run_button != null:
			run_button.is_active = player.is_running


func _find_player() -> Player:
	return NodeUtils.find_player(self)


func _on_flashlight_pressed() -> void:
	flashlight_pressed.emit()
	if player != null:
		player.toggle_flashlight()
	else:
		_simulate_action("toggle_flashlight")


func _on_run_pressed() -> void:
	run_pressed.emit()
	if player != null:
		player.toggle_running_mode()
	else:
		_simulate_action("sprint")


func _on_interact_pressed() -> void:
	interact_pressed.emit()
	if player != null:
		player.interact()
	else:
		_simulate_action("interact")


func _simulate_action(action_name: String) -> void:
	if InputMap.has_action(action_name):
		Input.action_press(action_name)
		if get_tree() != null:
			get_tree().process_frame.connect(func() -> void: Input.action_release(action_name), CONNECT_ONE_SHOT)


func _on_player_flashlight_toggled(is_on: bool) -> void:
	if flashlight_button != null:
		flashlight_button.is_active = is_on
		flashlight_button.bounce()


func _on_player_running_toggled(is_running: bool) -> void:
	if run_button != null:
		run_button.is_active = is_running
		run_button.bounce()


func _on_player_interacted() -> void:
	if interact_button != null:
		interact_button.bounce()


func _process(_delta: float) -> void:
	if is_instance_valid(player) and flashlight_button != null:
		flashlight_button.disabled = player.flashlight_ctrl.locked
		flashlight_button.tooltip_text = "Bawal sumilip habang nagbibilang" if flashlight_button.disabled else "Flashlight (F)"
