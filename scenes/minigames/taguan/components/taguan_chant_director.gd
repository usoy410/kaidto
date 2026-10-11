class_name TaguanChantDirector
extends RefCounted

## Coordinates the 15-second "Tagu-taguan" chant cadence and base boundary enforcement.
##
## Offloads countdown cadence, authentic chant verses, and Seeker boundary clamping (<150 lines).

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")

## Emitted on each second of the counting chant.
signal count_tick(remaining_seconds: int, chant_line: String)

## Emitted when the Seeker steps outside the Base circle during counting.
signal seeker_cheat_warning(seeker: Node2D)

## Total duration in seconds for the hiding chant phase.
var counting_duration: int = 15

## Countdown timer remaining seconds.
var countdown_seconds: int = 15

## Accumulated delta timer for 1-second counting cadence.
var _tick_timer: float = 0.0

## Cooldown debounce timer for Seeker cheating boundary warnings.
var _taya_cheat_warning_timer: float = 0.0

## Number of times the Seeker attempted to leave the base circle during counting.
var cheat_warning_count: int = 0


## Resets the countdown and debounce timers for a new match.
func reset(duration: int = 15) -> void:
	counting_duration = duration
	countdown_seconds = duration
	_tick_timer = 0.0
	_taya_cheat_warning_timer = 0.0
	cheat_warning_count = 0


## Processes the 1-second counting cadence. Returns a result dictionary.
func process_counting(delta: float) -> Dictionary:
	_tick_timer += delta
	if _tick_timer >= 1.0:
		_tick_timer -= 1.0
		countdown_seconds -= 1

		var chant_line := get_chant_verse(countdown_seconds)
		count_tick.emit(countdown_seconds, chant_line)

		return {
			"ticked": true,
			"remaining": countdown_seconds,
			"chant_line": chant_line,
			"ended": countdown_seconds <= 0,
		}

	return {"ticked": false, "remaining": countdown_seconds, "chant_line": "", "ended": false}


## Enforces physical base circle boundary restriction on the Seeker during counting.
func enforce_boundary(taya: Node2D, base_pos: Vector2, boundary_radius: float, delta: float, is_player: bool = false) -> bool:
	if _taya_cheat_warning_timer > 0.0:
		_taya_cheat_warning_timer -= delta

	if taya == null:
		return false

	# If NPC is the Seeker, ensure they remain stationary at base facing north
	if taya is PlaymateScript and not is_player:
		taya.stop_movement()

	var to_taya := taya.global_position - base_pos
	var dist := to_taya.length()

	if dist > boundary_radius:
		# Clamp Seeker strictly inside the chalk boundary circle
		taya.global_position = base_pos + to_taya.normalized() * boundary_radius
		if "velocity" in taya and taya.velocity is Vector2:
			taya.velocity = Vector2.ZERO
		if taya.has_method("stop_movement"):
			taya.stop_movement()

		if _taya_cheat_warning_timer <= 0.0:
			_taya_cheat_warning_timer = 2.5
			cheat_warning_count += 1
			seeker_cheat_warning.emit(taya)
			return true

	return false


## Converts remaining seconds into authentic Tagu-taguan chant lines.
func get_chant_verse(seconds: int) -> String:
	match seconds:
		15, 14: return "Tagu-taguan, maliwanag ang buwan!"
		13, 12, 11: return "Masarap maglaro sa dilim-diliman..."
		10, 9, 8: return "Pag kabilang ko ng sampu, nakatago na kayo!"
		7, 6, 5: return "Isa, dalawa, tatlo, apat, lima..."
		4, 3, 2: return "Anim, pito, walo, siyam..."
		1: return "SAMPU!"
		_: return "Nakatago na ba kayo? HETO NA AKO!"
