extends RefCounted

signal notice(text: String)
signal close_tag
signal finished

enum Phase { SELECTION, PLAY, DECISION, OVER }
enum SlipperState { HELD, FLIGHT, GROUND, CARRIED }
enum CanState { UPRIGHT, FALLEN, CARRYING }

const FIELD := Rect2(44, 58, 872, 404)
const CAN := Vector2(480, 203)
const CAN_ZONE_RADIUS := 42.0
const LINE := 365.0
const TAG_REACH := 30.0
const RESET_TIME := 2.2
const CAN_REACH := 34.0
const CAN_HIT_RADIUS := 18.0
const CAN_HEIGHT := 22.0
const PICKUP_REACH := 25.0
const THROW_SCALE := 2.65
const DURATION := 180.0
const FLIGHT_TIME := 0.62
const MAX_PULL := 140.0
const MIN_PLAYERS := 3

class Pamato:
	var state := SlipperState.HELD
	var position := Vector2.ZERO
	var missed := false

class Runner:
	var title: String
	var position: Vector2
	var facing := Vector2.UP
	var moving := false
	var dash := 0.0
	var roll := 0.0
	var dash_cd := 0.0
	var roll_cd := 0.0
	var used_spare := false
	var slippers: Array[Pamato] = [Pamato.new(), Pamato.new()]

var runners: Array[Runner] = []
var phase := Phase.SELECTION
var taya := -1
var thrower := 0
var remaining := DURATION
var can_state := CanState.UPRIGHT
var can_position := CAN
var can_reset := 0.0
var airborne: Pamato
var flight_start := Vector2.ZERO
var flight_end := Vector2.ZERO
var flight_time := 0.0
var height := 0.0
var turn_age := 0.0
var clean_returns := 0
var can_hits := 0
var admitted := 0

var _selection_distances: Array[float] = []
var _first_candidate := 0
var _pending_tag := -1

func setup(names: Array[String]) -> void:
	runners.clear()
	_selection_distances.clear()
	phase = Phase.SELECTION
	taya = -1
	thrower = 0
	remaining = DURATION
	turn_age = 0.0
	clean_returns = 0
	can_hits = 0
	admitted = 0
	_first_candidate = 0
	_pending_tag = -1
	airborne = null
	_reset_can()
	var start_x := CAN.x - (names.size() - 1) * 24.0
	for i in names.size():
		var runner := Runner.new()
		runner.title = names[i]
		runner.position = Vector2(start_x + i * 48.0, CAN.y)
		runner.facing = Vector2.DOWN
		runners.append(runner)

func _place_runners() -> void:
	var slot := 0
	var start_x := 480.0 - (runners.size() - 2) * 45.0
	for i in runners.size():
		var runner := runners[i]
		if i == taya:
			runner.position = CAN + Vector2(56, -24)
		else:
			runner.position = Vector2(start_x + slot * 90, 412)
			slot += 1
		runner.moving = false
		runner.dash = 0.0
		runner.roll = 0.0
		runner.used_spare = false
		runner.facing = Vector2.DOWN if i == taya else Vector2.UP
		for pamato in runner.slippers:
			pamato.state = SlipperState.HELD
			pamato.missed = false

func can_throw(index: int) -> bool:
	if thrower != index or airborne != null: return false
	if phase == Phase.SELECTION: return true
	return phase == Phase.PLAY and _ready_slipper(index) != null

func _ready_slipper(index: int) -> Pamato:
	var runner := runners[index]
	if index == taya or runner.position.y < LINE: return null
	if not has_thrown(index): return runner.slippers[0]
	if runner.used_spare: return null
	var held: Pamato
	for pamato in runner.slippers:
		if pamato.state == SlipperState.HELD and held == null: held = pamato
		if pamato.state == SlipperState.GROUND and not pamato.missed: return null
	return held

func has_thrown(index: int) -> bool:
	for pamato in runners[index].slippers:
		if pamato.state != SlipperState.HELD: return true
	return false

func is_returning(index: int) -> bool:
	for pamato in runners[index].slippers:
		if pamato.state == SlipperState.CARRIED: return true
	return false

func can_tag(index: int) -> bool:
	return phase == Phase.PLAY and can_state == CanState.UPRIGHT and index != taya \
		and runners[index].position.y < LINE and is_returning(index)

func landing(pull: Vector2) -> Vector2:
	return (runners[thrower].position + pull.limit_length(MAX_PULL) * THROW_SCALE).clamp(FIELD.position, FIELD.end)

static func arc_height(progress: float) -> float:
	return 100.0 * progress * (1.0 - progress)

static func flight_position(start: Vector2, end: Vector2, progress: float) -> Vector2:
	return start.lerp(end, progress)

func toss(pull: Vector2) -> void:
	if thrower < 0 or not can_throw(thrower) or pull.length() < 12.0: return
	var actor := runners[thrower]
	flight_start = actor.position
	flight_end = landing(pull)
	airborne = actor.slippers[0] if phase == Phase.SELECTION else _ready_slipper(thrower)
	if phase == Phase.PLAY and has_thrown(thrower): actor.used_spare = true
	airborne.state = SlipperState.FLIGHT
	airborne.position = flight_start
	airborne.missed = true
	flight_time = 0.0
	height = 0.0
	actor.facing = pull.normalized()

func quick_aim() -> void:
	if not can_throw(0): return
	var player := runners[0]
	var target := Vector2(player.position.x, LINE) if phase == Phase.SELECTION else CAN
	toss((target - player.position) / THROW_SCALE)

func can_evade() -> bool:
	return phase == Phase.PLAY and taya != 0 and has_thrown(0)

func dash() -> void:
	var player := runners[0]
	if not can_evade() or player.dash_cd > 0.0 or player.roll > 0.0: return
	player.dash = 0.55
	player.dash_cd = 3.75

func roll(direction: Vector2) -> void:
	var player := runners[0]
	if not can_evade() or player.roll_cd > 0.0: return
	if not direction.is_zero_approx(): player.facing = direction.normalized()
	player.roll = 0.30
	player.roll_cd = 3.0

func tick(delta: float, direction: Vector2) -> void:
	if phase == Phase.DECISION or phase == Phase.OVER: return
	turn_age += delta
	if phase == Phase.SELECTION:
		_tick_selection(delta)
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining == 0.0:
		phase = Phase.OVER
		finished.emit()
		return

	_move_runners(delta, direction)
	_update_can(delta)
	_update_retrievals()
	if airborne != null: _fly(delta)
	if _check_tags(): return
	if airborne == null and thrower >= 0 and not can_throw(thrower):
		_advance_turn()
	if thrower < 0: _select_thrower()
	if thrower > 0 and can_throw(thrower) and turn_age > 0.8:
		var aim := CAN + Vector2(sin(remaining * 2.4) * 30.0, -16.0)
		toss((aim - runners[thrower].position) / THROW_SCALE)

func _tick_selection(delta: float) -> void:
	if airborne != null:
		_fly(delta)
	elif thrower > 0 and turn_age > 0.65:
		var runner := runners[thrower]
		var offset := randf_range(-34.0, 34.0)
		toss((Vector2(runner.position.x, LINE + offset) - runner.position) / THROW_SCALE)

func _move_runners(delta: float, direction: Vector2) -> void:
	var player := runners[0]
	player.dash_cd = maxf(0.0, player.dash_cd - delta)
	player.roll_cd = maxf(0.0, player.roll_cd - delta)
	player.dash = maxf(0.0, player.dash - delta)
	player.roll = maxf(0.0, player.roll - delta)
	for i in runners.size():
		var runner := runners[i]
		var motion := direction.limit_length() if i == 0 else _ai(i)
		if runner.roll > 0.0: motion = runner.facing
		var speed := 157.0 if i == 0 else (119.0 if i == taya else 123.0)
		if runner.dash > 0.0: speed *= 1.7
		if runner.roll > 0.0: speed *= 2.0
		runner.moving = not motion.is_zero_approx()
		if runner.moving: runner.facing = motion.normalized()
		var minimum := FIELD.position
		var maximum := FIELD.end
		if i == taya: maximum.y = LINE
		elif not has_thrown(i): minimum.y = LINE
		runner.position = (runner.position + motion * speed * delta).clamp(minimum, maximum)

func _ai(index: int) -> Vector2:
	var runner := runners[index]
	var goal := runner.position
	if index == taya:
		match can_state:
			CanState.FALLEN: goal = can_position
			CanState.CARRYING: goal = CAN
			CanState.UPRIGHT:
				var target := _nearest_taggable()
				goal = runners[target].position if target >= 0 else CAN + Vector2(56, -24)
	elif not can_throw(index):
		if is_returning(index):
			goal = Vector2(runner.position.x, LINE + 8.0)
		else:
			var distance := INF
			for pamato in runner.slippers:
				if pamato.state == SlipperState.GROUND and runner.position.distance_squared_to(pamato.position) < distance:
					distance = runner.position.distance_squared_to(pamato.position)
					goal = pamato.position
	return runner.position.direction_to(goal) if runner.position.distance_to(goal) > 4.0 else Vector2.ZERO

func _fly(delta: float) -> void:
	var previous := airborne.position
	var previous_progress := flight_time / FLIGHT_TIME
	flight_time = minf(flight_time + delta, FLIGHT_TIME)
	var progress := flight_time / FLIGHT_TIME
	airborne.position = flight_position(flight_start, flight_end, progress)
	height = arc_height(progress)
	if phase == Phase.PLAY and can_state == CanState.UPRIGHT:
		var contact := Geometry2D.get_closest_point_to_segment(CAN, previous, airborne.position)
		var step_distance := previous.distance_to(airborne.position)
		var fraction := previous.distance_to(contact) / step_distance if step_distance > 0.0 else 0.0
		var contact_height := arc_height(lerpf(previous_progress, progress, fraction))
		if contact.distance_to(CAN) <= CAN_HIT_RADIUS and contact_height <= CAN_HEIGHT:
			_topple_can()

	if progress < 1.0: return
	var missed := airborne.missed
	airborne.state = SlipperState.GROUND
	airborne = null
	if phase == Phase.SELECTION:
		_finish_selection_toss()
	else:
		if thrower == 0 and missed and can_state == CanState.UPRIGHT:
			notice.emit("Can still upright. Retrieve your pamato or wait for a spare throw.")
		_advance_turn()

func _finish_selection_toss() -> void:
	_selection_distances.append(absf(flight_end.y - LINE))
	if _selection_distances.size() < runners.size():
		_set_thrower(thrower + 1)
		notice.emit("%s aims for the toe line." % runners[thrower].title)
		return
	var farthest := 0
	for i in range(1, runners.size()):
		if _selection_distances[i] > _selection_distances[farthest]: farthest = i
	taya = farthest
	_start_round(0)

func _topple_can() -> void:
	can_state = CanState.FALLEN
	can_reset = 0.0
	var direction := flight_start.direction_to(flight_end)
	var follow_through := maxf(0.0, (flight_end - CAN).dot(direction))
	var displacement := 18.0 + minf(72.0, follow_through * 1.4)
	can_position = (CAN + direction * displacement).clamp(FIELD.position, Vector2(FIELD.end.x, LINE - 4.0))
	if airborne.missed and thrower == 0: can_hits += 1
	airborne.missed = false
	notice.emit("Can outside the circle!" if can_position.distance_to(CAN) > CAN_ZONE_RADIUS else "Can down!")

func _update_can(delta: float) -> void:
	if can_state == CanState.UPRIGHT: return
	var guard := runners[taya]
	if can_state == CanState.FALLEN:
		if guard.position.distance_to(can_position) > CAN_REACH:
			can_reset = 0.0
			return
		if can_position.distance_to(CAN) > CAN_ZONE_RADIUS:
			can_state = CanState.CARRYING
			notice.emit("Bring the can back to the chalk circle." if taya == 0 else "The tayá is bringing the can back.")
			return
	else:
		can_position = guard.position
		if can_position.distance_to(CAN) > CAN_REACH * 0.5:
			can_reset = 0.0
			return
	can_reset += delta
	if can_reset < RESET_TIME: return
	_reset_can()
	notice.emit("Can upright. The tayá can tag hitters carrying a slipper.")

func _reset_can() -> void:
	can_position = CAN
	can_state = CanState.UPRIGHT
	can_reset = 0.0

func _update_retrievals() -> void:
	for i in runners.size():
		if i == taya: continue
		var runner := runners[i]
		var safe := runner.position.y >= LINE
		for pamato in runner.slippers:
			if pamato.state == SlipperState.GROUND and safe == (pamato.position.y >= LINE) \
					and runner.position.distance_to(pamato.position) <= PICKUP_REACH:
				pamato.state = SlipperState.HELD if safe else SlipperState.CARRIED
				if i == 0 and not safe: notice.emit("Pamato picked up. Get back behind the toe line.")
			elif pamato.state == SlipperState.CARRIED and safe:
				pamato.state = SlipperState.HELD
				if i == 0: clean_returns += 1
		if runner.used_spare and not has_thrown(i): runner.used_spare = false

func _nearest_taggable() -> int:
	var target := -1
	var distance := INF
	for i in runners.size():
		if not can_tag(i): continue
		var separation := runners[taya].position.distance_squared_to(runners[i].position)
		if separation < distance:
			target = i
			distance = separation
	return target

func _check_tags() -> bool:
	var target := _nearest_taggable()
	if target < 0: return false
	var distance := runners[taya].position.distance_to(runners[target].position)
	if distance > TAG_REACH: return false
	if target == 0 and distance > 21.0:
		_pending_tag = target
		phase = Phase.DECISION
		close_tag.emit()
	else:
		_swap_taya(target)
	return true

func resolve_call(admit: bool) -> void:
	if phase != Phase.DECISION: return
	if admit: admitted += 1
	_swap_taya(_pending_tag)

func _swap_taya(tagged: int) -> void:
	var previous := taya
	taya = tagged
	_start_round(previous)

func _start_round(first_candidate: int) -> void:
	phase = Phase.PLAY
	airborne = null
	_pending_tag = -1
	_reset_can()
	_place_runners()
	_first_candidate = first_candidate
	_set_thrower(-1)
	_select_thrower()
	notice.emit("%s is tayá." % runners[taya].title)

func _select_thrower() -> void:
	for offset in runners.size():
		var candidate := (_first_candidate + offset) % runners.size()
		if _ready_slipper(candidate) != null:
			_set_thrower(candidate)
			return

func _advance_turn() -> void:
	_first_candidate = (thrower + 1) % runners.size()
	_set_thrower(-1)

func _set_thrower(index: int) -> void:
	thrower = index
	turn_age = 0.0
