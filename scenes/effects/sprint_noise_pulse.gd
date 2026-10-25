class_name SprintNoisePulse
extends Node2D

## A brief, static sound origin rather than a marker following the runner.
const RADIUS := 120.0
const LIFETIME := 0.6
var source: Node2D
var _age := 0.0


func _ready() -> void:
	add_to_group("sprint_noise_pulses")
	z_index = 2


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME or not FootstepSpawner.is_taguan_match_active(self):
		queue_free()
		return
	var player := NodeUtils.find_player(self)
	var coord := NodeUtils.find_taguan_coordinator(self)
	var eyes_closed: bool = coord != null and int(coord.phase) == 2 and coord.taya == player
	visible = player != null and not eyes_closed and (source == player or player.global_position.distance_to(global_position) <= RADIUS)
	queue_redraw()


func _draw() -> void:
	var progress := clampf(_age / LIFETIME, 0.0, 1.0)
	var radius := maxf(1, RADIUS * progress)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(0.2, 0.13, 0.06, (1.0 - progress) * 0.6), 4.0)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(1, 0.75, 0.35, (1.0 - progress) * 0.85), 2.0)
