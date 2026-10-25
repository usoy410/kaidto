class_name StaminaController
extends RefCounted

## Shared sprint budget with hysteresis: empty locks sprint until 25% recovery.
var max_stamina := 100.0
var drain_rate := 25.0
var regeneration_rate := 15.0
var recovery_fraction := 0.25
var exhausted_speed := 70.0
var current := 100.0
var exhausted := false


## Only moving sprint attempts consume energy; exhausted movement regenerates it.
func update(delta: float, sprint_requested: bool, moving: bool) -> void:
	if delta <= 0.0: return
	if sprint_requested and moving and not exhausted:
		current = maxf(0.0, current - drain_rate * delta)
		if current <= 0.00001:
			current = 0.0
			exhausted = true
	else:
		current = minf(max_stamina, current + regeneration_rate * delta)
		if exhausted and current >= max_stamina * recovery_fraction:
			exhausted = false


## Exhaustion is a hard speed cap; normal walk and sprint values stay configurable.
func get_speed(walk_speed: float, sprint_speed: float, sprint_requested: bool) -> float:
	if exhausted: return minf(walk_speed, exhausted_speed)
	return sprint_speed if sprint_requested else walk_speed


## Resting at home restores the full budget for the next outing.
func reset() -> void:
	current = max_stamina
	exhausted = false


## Planning preview uses a copy so choosing cover never spends real stamina.
func sprint_distance_in(seconds: float, walk_speed: float, sprint_speed: float) -> float:
	var preview := StaminaController.new()
	for property in ["max_stamina", "drain_rate", "regeneration_rate", "recovery_fraction", "exhausted_speed", "current", "exhausted"]:
		preview.set(property, get(property))
	var distance := 0.0
	var remaining := maxf(0.0, seconds)
	while remaining > 0.00001:
		var delta := minf(0.1, remaining)
		preview.update(delta, true, true)
		distance += preview.get_speed(walk_speed, sprint_speed, true) * delta
		remaining -= delta
	return distance
