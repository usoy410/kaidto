extends RefCounted

signal notice(text: String)
signal close_tag
signal finished

enum Phase { AIM, FLIGHT, RETRIEVE, DECISION, OVER }

const FIELD := Rect2(44, 58, 872, 404)
const CAN := Vector2(480, 203)
const LINE := 365.0
const TAG_REACH := 30.0
const RESET_TIME := 2.65
const TAG_GRACE := 0.65
const CAN_REACH := 34.0
const CAN_HIT_RADIUS := 18.0
const CAN_HEIGHT := 22.0
const THROW_SCALE := 2.65
const DURATION := 180.0
const FLIGHT_TIME := 0.62
const MAX_PULL := 140.0

class Runner:
	var title: String
	var position: Vector2
	var facing := Vector2.UP
	var moving := false
	var dash := 0.0
	var roll := 0.0
	var dash_cd := 0.0
	var roll_cd := 0.0

var runners: Array[Runner] = []
var phase := Phase.AIM
var taya := 2
var thrower := 0
var remaining := DURATION
var scores := [0, 0]
var can_up := true
var can_reset := 0.0
var tag_grace := 0.0
var slipper := Vector2.ZERO
var flight_start := Vector2.ZERO
var flight_end := Vector2.ZERO
var flight_time := 0.0
var height := 0.0
var has_slipper := true
var turn_age := 0.0
var clean_returns := 0
var admitted := 0

func setup(names: Array[String]) -> void:
	for title in names:
		var runner := Runner.new()
		runner.title = title
		runners.append(runner)
	_place_runners()

func _place_runners() -> void:
	for i in runners.size():
		var runner := runners[i]
		runner.position = CAN + Vector2(56, -24) if i == taya else Vector2(390 + i * 90, 412)
		runner.moving = false
		runner.dash = 0.0
		runner.roll = 0.0
		runner.facing = Vector2.DOWN if i == taya else Vector2.UP

func landing(pull: Vector2) -> Vector2:
	return (runners[thrower].position + pull.limit_length(MAX_PULL) * THROW_SCALE).clamp(FIELD.position, FIELD.end)

static func arc_height(progress: float) -> float:
	return 100.0 * progress * (1.0 - progress)

static func flight_position(start: Vector2, end: Vector2, progress: float) -> Vector2:
	return start.lerp(end, progress)

func toss(pull: Vector2) -> void:
	if phase != Phase.AIM or pull.length() < 12.0: return
	var actor := runners[thrower]
	if actor.position.y < LINE: return
	flight_start = actor.position
	flight_end = landing(pull)
	slipper = flight_start
	flight_time = 0.0
	height = 0.0
	has_slipper = false
	actor.facing = pull.normalized()
	phase = Phase.FLIGHT
	notice.emit("%s throws the pamato!" % actor.title)

func quick_aim() -> void:
	if thrower == 0: toss((CAN - runners[0].position) / THROW_SCALE)

func dash() -> void:
	var player := runners[0]
	if thrower != 0 or phase != Phase.RETRIEVE or player.dash_cd > 0.0 or player.roll > 0.0: return
	player.dash = 0.55
	player.dash_cd = 3.75
	notice.emit("Quick dash!")

func roll(direction: Vector2) -> void:
	var player := runners[0]
	if thrower != 0 or phase != Phase.RETRIEVE or player.roll_cd > 0.0: return
	if not direction.is_zero_approx(): player.facing = direction.normalized()
	player.roll = 0.30
	player.roll_cd = 3.0
	notice.emit("Dodge roll!")

func tick(delta: float, direction: Vector2) -> void:
	if phase == Phase.DECISION or phase == Phase.OVER: return
	remaining = maxf(0.0, remaining - delta)
	if remaining == 0.0:
		phase = Phase.OVER
		finished.emit()
		return
	turn_age += delta
	var player := runners[0]
	player.dash = maxf(0.0, player.dash - delta)
	player.roll = maxf(0.0, player.roll - delta)
	player.dash_cd = maxf(0.0, player.dash_cd - delta)
	player.roll_cd = maxf(0.0, player.roll_cd - delta)
	for i in runners.size():
		var runner := runners[i]
		var motion := direction.limit_length() if i == 0 else _ai(i)
		if runner.roll > 0.0: motion = runner.facing
		var speed := 157.0 if i == 0 else (119.0 if i == taya else 123.0)
		if runner.dash > 0.0: speed *= 1.7
		if runner.roll > 0.0: speed *= 2.0
		runner.moving = not motion.is_zero_approx()
		if runner.moving: runner.facing = motion.normalized()
		var bounds := FIELD
		if i != taya and (i != thrower or phase != Phase.RETRIEVE): bounds.position.y = LINE
		runner.position = (runner.position + motion * speed * delta).clamp(bounds.position, FIELD.end)
	match phase:
		Phase.AIM:
			if thrower != 0 and turn_age > 1.1:
				var aim := CAN + Vector2(sin(remaining * 2.4) * 30, 0)
				toss((aim - runners[thrower].position) / THROW_SCALE)
		Phase.FLIGHT:
			_fly(delta)
		Phase.RETRIEVE:
			_retrieve(delta)

func _ai(i: int) -> Vector2:
	var actor := runners[i]
	var active := runners[thrower]
	var goal := actor.position
	if i == taya:
		if phase != Phase.RETRIEVE: goal = CAN + Vector2(57, -25)
		elif not can_up or tag_grace > 0.0: goal = CAN
		elif active.position.y < LINE - 3: goal = active.position
		else: goal = CAN + Vector2(45, 22)
	elif i == thrower and phase == Phase.RETRIEVE:
		goal = Vector2(active.position.x, 418) if has_slipper else slipper
	return actor.position.direction_to(goal) if actor.position.distance_to(goal) > 4 else Vector2.ZERO

func _fly(delta: float) -> void:
	var previous := slipper
	var previous_progress := flight_time / FLIGHT_TIME
	flight_time += delta
	var progress := minf(flight_time / FLIGHT_TIME, 1.0)
	slipper = flight_position(flight_start, flight_end, progress)
	height = arc_height(progress)
	var contact := Geometry2D.get_closest_point_to_segment(CAN, previous, slipper)
	var step_distance := previous.distance_to(slipper)
	var fraction := previous.distance_to(contact) / step_distance if step_distance > 0.0 else 0.0
	var contact_height := arc_height(lerpf(previous_progress, progress, fraction))
	if can_up and contact.distance_to(CAN) <= CAN_HIT_RADIUS and contact_height <= CAN_HEIGHT:
		can_up = false
		can_reset = 0.0
		scores[int(thrower != 0)] += 1
		if thrower == 0:
			notice.emit("Can down! Run to the marked slipper.")
		elif taya == 0:
			notice.emit("Can down! Stay beside it to set it upright.")
		else:
			notice.emit("%s knocked down the can." % runners[thrower].title)
	if progress == 1.0:
		phase = Phase.RETRIEVE
		if can_up:
			notice.emit("Can still standing! Watch the taya." if thrower == 0 else "The can is still standing.")

func _retrieve(delta: float) -> void:
	var guard := runners[taya]
	var active := runners[thrower]
	var previous_grace := tag_grace
	tag_grace = maxf(0.0, tag_grace - delta)
	if previous_grace > 0.0 and tag_grace == 0.0:
		notice.emit("Go! Tag the thrower before the chalk line." if taya == 0 else "The taya can tag now!")
	if not can_up:
		if guard.position.distance_to(CAN) <= CAN_REACH:
			can_reset += delta
			# A replacement takes time, giving the thrower a retrieval window.
			if can_reset >= RESET_TIME:
				can_up = true
				tag_grace = TAG_GRACE
				notice.emit("Can reset! Wait for the gold ring." if taya == 0 else "Can reset! Run before the taya gives chase.")
		else: can_reset = 0.0
	if not has_slipper and active.position.distance_to(slipper) <= 25:
		has_slipper = true
		notice.emit("Slipper recovered! Cross the highlighted chalk line." if thrower == 0 else "%s recovered the slipper." % active.title)
	if can_up and tag_grace <= 0.0 and active.position.y < LINE and active.roll <= 0.0:
		var distance := active.position.distance_to(guard.position)
		if distance <= TAG_REACH:
			if thrower == 0 and distance > 21.0:
				phase = Phase.DECISION
				close_tag.emit()
			else: _swap_taya()
			return
	if has_slipper and active.position.y >= LINE and can_up:
		if thrower == 0: clean_returns += 1
		_next_turn()

func resolve_call(admit: bool) -> void:
	if phase != Phase.DECISION: return
	if admit: admitted += 1
	_swap_taya()
	if not admit: notice.emit("The tag stands. Kaidto is the new taya.")

func _swap_taya() -> void:
	var old := taya
	taya = thrower
	thrower = old
	_place_runners()
	_begin_turn()
	notice.emit("Taya! %s now guards the can." % runners[taya].title)

func _next_turn() -> void:
	thrower = 3 - taya - thrower
	_begin_turn()
	notice.emit("%s's turn to throw." % runners[thrower].title)

func _begin_turn() -> void:
	phase = Phase.AIM
	turn_age = 0.0
	has_slipper = true
	can_up = true
	can_reset = 0.0
	tag_grace = 0.0
