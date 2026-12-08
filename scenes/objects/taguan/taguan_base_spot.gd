class_name TaguanBaseSpot
extends Area2D

## Interactive Base Tree Spot for Taguan (Hide & Seek) in Project Kaidto.
##
## Allows players to dynamically choose their "Mother Tree" (Base) by walking
## up to an eligible tree in the barrio and pressing E.
## During active gameplay, acts as the sanctuary base where hiders tag to "Save!".

## Emitted when this tree is designated as the active base for Taguan.
signal base_selected(base_spot: TaguanBaseSpot)

## Emitted when a player or NPC successfully reaches and touches the base tree.
signal base_tagged(actor: Node2D)

@export_group("Base Configuration")
## Human-readable landmark name (e.g. "Puno ng Mangga", "Acacia sa Kubo").
@export var tree_name: String = "Puno ng Mangga"

## Whether this tree is currently selected as the active Taguan base.
@export var is_active_base: bool = false:
	set(value):
		is_active_base = value
		queue_redraw()

@export_group("Chalk Marker Styling")
## Color of the traditional ground chalk / charcoal boundary ring.
@export var chalk_color: Color = Color(0.96, 0.94, 0.82, 0.75)

## Radius of the chalk boundary ring in pixels.
@export var chalk_radius: float = 56.0

## Whether an active Taguan minigame match is in progress.
var is_game_active := false

## The player currently within interaction range.
var _player_inside: Node2D

## Reference to DayNightCycle in the scene.
var _day_night_cycle: DayNightCycle = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	add_to_group("taguan_base_spots")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	_get_day_night_cycle()
	# Draw the chalk ring beneath characters.
	z_index = 0
	queue_redraw()


## Discovers or retrieves the DayNightCycle from the scene tree.
func _get_day_night_cycle() -> DayNightCycle:
	if _day_night_cycle == null or not is_instance_valid(_day_night_cycle):
		_day_night_cycle = NodeUtils.find_day_night_cycle(self)
		if _day_night_cycle != null:
			if not _day_night_cycle.night_started.is_connected(_on_day_night_transition):
				_day_night_cycle.night_started.connect(_on_day_night_transition)
			if not _day_night_cycle.morning_started.is_connected(_on_day_night_transition):
				_day_night_cycle.morning_started.connect(_on_day_night_transition)
	return _day_night_cycle


## Checks whether it is nocturnal hours where Taguan is culturally played.
## Defaults to true if DayNightCycle is absent (e.g. in headless unit tests).
func is_night_time() -> bool:
	var dnc := _get_day_night_cycle()
	if dnc == null:
		return true
	return dnc.is_night()


## Handles atmospheric time period changes between day and night.
func _on_day_night_transition() -> void:
	if not is_game_active and not is_night_time() and is_active_base:
		is_active_base = false


func _draw() -> void:
	# Render the authentic barrio chalk ring on the ground when designated as base
	if is_active_base:
		draw_arc(Vector2.ZERO, chalk_radius, 0.0, TAU, 36, chalk_color, 2.5, true)
		# Subtle inner accent line
		var inner_color := Color(chalk_color.r, chalk_color.g, chalk_color.b, chalk_color.a * 0.4)
		draw_arc(Vector2.ZERO, chalk_radius - 4.0, 0.0, TAU, 36, inner_color, 1.0, true)


## Handles body entering the tree base perimeter.
func _on_body_entered(body: Node2D) -> void:
	if body.has_signal("interacted"):
		_player_inside = body
		if not body.interacted.is_connected(_on_player_interacted):
			body.interacted.connect(_on_player_interacted)
	elif is_game_active and (body.is_in_group("playmates") or body is CharacterBody2D):
		# Autonomous Playmate NPC reached the active base during Taguan
		base_tagged.emit(body)


## Handles body leaving the tree base perimeter.
func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		if body.interacted.is_connected(_on_player_interacted):
			body.interacted.disconnect(_on_player_interacted)
		_player_inside = null


## Triggered via Player.interacted signal or direct script invocation.
func _on_player_interacted() -> void:
	if _player_inside != null:
		interact(_player_inside)


## Primary interaction hook for choosing or tagging a base.
func interact(actor: Node2D) -> void:
	var coordinator := NodeUtils.find_taguan_coordinator(self) as TaguanMatchCoordinator
	if coordinator != null and coordinator.phase != TaguanMatchCoordinator.MatchPhase.IDLE:
		if coordinator.active_base == self:
			base_tagged.emit(actor)
		return
	if not is_night_time() and not is_game_active:
		# Taguan is strictly nocturnal in Philippine culture ("maliwanag ang buwan")
		_notify_hud("Sa gabi pa ang Taguan!", "Maliwanag pa ang araw. Hintayin ang 6:00 PM.")
		return

	if not is_active_base:
		# Designate this tree as the active base
		set_as_active_base()
		base_selected.emit(self)
		_notify_hud("Napiling Base Tree!", "%s ang Mother Tree ng Taguan." % [tree_name])
	else:
		# Already the active base: trigger Taguan "Save!" / Base Tag
		base_tagged.emit(actor)


## Designates this spot as the active base, automatically deselecting other trees.
func set_as_active_base() -> void:
	is_active_base = true
	if is_inside_tree():
		get_tree().call_group("taguan_base_spots", "deactivate_if_other", self)
	elif get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling is TaguanBaseSpot and sibling != self:
				sibling.deactivate_if_other(self)


## Called across the "taguan_base_spots" group to ensure only one base is active.
func deactivate_if_other(selected_spot: TaguanBaseSpot) -> void:
	if self != selected_spot and is_active_base:
		is_active_base = false


## Broadcasts notification message to the hanging wooden signboard HUD if available.
func _notify_hud(title: String, subtitle: String = "") -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for h in get_tree().get_nodes_in_group("hud"):
		if h.has_method("show_notification"):
			h.show_notification(title, subtitle)
			return
