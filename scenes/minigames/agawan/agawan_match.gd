extends RefCounted
## Simulation in court coordinates. The view and input adapter share these rules.

const Ground = preload("res://scenes/minigames/agawan/agawan_ground.gd")

signal notice(text: String)
signal runner_tagged(tagger: Runner, target: Runner, tag_spot: Vector2)
signal finished(winner: int)

enum Order { ATTACK, DEFEND, RESCUE }

const FIELD := Rect2(48, 58, 864, 404)
const BASES := [Vector2(105, 260), Vector2(855, 260)]
const BASE_RADIUS := 42.0
const FORMATION := [Vector2(-19, -22), Vector2(24, 0), Vector2(-19, 22)]
const TAG_RADIUS := 27.0
const RESCUE_RADIUS := 30.0
const DURATION := 300.0
const SPEED := 151.0

class Runner:
	var title: String
	var team: int
	var position: Vector2
	var facing := Vector2.RIGHT
	var moving := false
	var at_home := true
	var fresh := 0.0
	var captured := false
	var waiting_slot := -1
	var protection := 0.0
	var sprint := 0.0
	var roll := 0.0
	var sprint_cooldown := 0.0
	var roll_cooldown := 0.0

var ground := Ground.new()
var runners: Array[Runner] = []
var elapsed := 0.0
var time_left := DURATION
var order := Order.ATTACK
var order_before_rescue := Order.ATTACK
var rescue_runner := -1
var rally := 0.0
var rally_cooldown := 0.0
var rescues := 0
var tags := [0, 0]
var winner := -2

func setup(names: Array[String]) -> void:
	for i in names.size():
		var runner := Runner.new()
		runner.title = names[i]
		runner.team = i / 3
		var offset: Vector2 = FORMATION[i % 3]
		if runner.team == 1: offset.x *= -1
		runner.position = BASES[runner.team] + offset
		runners.append(runner)

func sprint() -> void:
	var player := runners[0]
	if player.captured or player.sprint_cooldown > 0.0 or player.roll > 0.0: return
	player.sprint = 0.85
	player.sprint_cooldown = 4.0
	notice.emit("Sprint burst!")

func dodge(direction: Vector2) -> void:
	var player := runners[0]
	if player.captured or player.roll_cooldown > 0.0: return
	if not direction.is_zero_approx(): player.facing = direction.normalized()
	player.roll = 0.34
	player.roll_cooldown = 3.0
	notice.emit("Dodge roll!")

func command(next_order: Order) -> void:
	if next_order == Order.RESCUE:
		if not has_caught_runners(0):
			notice.emit("Everyone is free.")
			return
		rescue_runner = _pick_rescuer(0)
		if rescue_runner < 0:
			notice.emit("You're the last free runner. Touch a caught teammate to free them.")
			return
		if order != Order.RESCUE: order_before_rescue = order
	else:
		rescue_runner = -1
	order = next_order
	var instruction: String
	match order:
		Order.ATTACK: instruction = "Attack the opposing tree."
		Order.DEFEND: instruction = "Defend your tree."
		Order.RESCUE:
			var rescuer := runners[rescue_runner]
			var teammate := _nearest_caught(rescuer)
			instruction = "%s is coming to help you." % rescuer.title if teammate == runners[0] else "%s is going to free %s." % [rescuer.title, teammate.title]
			var defender := runners[3 - rescue_runner]
			if not defender.captured: instruction += " %s covers home." % defender.title
	if rally_cooldown <= 0.0 and not runners[0].captured:
		rally = 3.0
		rally_cooldown = 14.0
		instruction += " Team Rally!"
	notice.emit(instruction)

func _nearest_caught(rescuer: Runner) -> Runner:
	var nearest: Runner
	var distance := INF
	for teammate in runners:
		if teammate.team != rescuer.team or not teammate.captured: continue
		var gap := rescuer.position.distance_squared_to(teammate.position)
		if gap < distance:
			nearest = teammate
			distance = gap
	return nearest

func _pick_rescuer(team: int) -> int:
	var nearest := INF
	var chosen := -1
	for i in range(1, runners.size()):
		var runner := runners[i]
		if runner.team != team or runner.captured: continue
		var teammate := _nearest_caught(runner)
		if teammate == null: continue
		var distance := runner.position.distance_squared_to(teammate.position)
		if distance < nearest:
			nearest = distance
			chosen = i
	return chosen

func tick(delta: float, input: Vector2) -> void:
	if winner != -2: return
	elapsed += delta
	time_left = maxf(0.0, time_left - delta)
	rally = maxf(0.0, rally - delta)
	rally_cooldown = maxf(0.0, rally_cooldown - delta)
	for i in runners.size():
		var runner := runners[i]
		runner.protection = maxf(0.0, runner.protection - delta)
		runner.sprint = maxf(0.0, runner.sprint - delta)
		runner.roll = maxf(0.0, runner.roll - delta)
		runner.sprint_cooldown = maxf(0.0, runner.sprint_cooldown - delta)
		runner.roll_cooldown = maxf(0.0, runner.roll_cooldown - delta)
		if runner.captured: continue
		var speed := SPEED if i == 0 else (112.0 if runner.team == 0 else 123.0)
		if rally > 0.0 and runner.team == 0: speed *= 1.24
		if runner.sprint > 0.0: speed *= 1.64
		if runner.roll > 0.0: speed *= 2.05
		var direction := input.limit_length() if i == 0 else _ai_direction(i, speed * delta)
		if runner.roll > 0.0: direction = runner.facing
		runner.moving = direction.length_squared() > 0.01 if i == 0 else not direction.is_zero_approx()
		if not runner.moving: continue
		runner.facing = direction.normalized()
		var next := runner.position + direction * speed * delta
		var previous := runner.position
		runner.position = Ground.move(previous, next.clamp(FIELD.position, FIELD.end))
		runner.moving = not runner.position.is_equal_approx(previous)
		var home := runner.position.distance_to(BASES[runner.team]) <= BASE_RADIUS
		if runner.at_home and not home:
			runner.fresh = elapsed
			if i == 0: notice.emit("Fresh tag!")
		elif i == 0 and home and not runner.at_home:
			notice.emit("Safe. Leave to refresh your tag.")
		runner.at_home = home
	_resolve_rescues()
	_resolve_tags()
	_resolve_objectives()
	if order == Order.RESCUE and not has_caught_runners(0):
		order = order_before_rescue
		rescue_runner = -1
	elif order == Order.RESCUE and (rescue_runner < 0 or runners[rescue_runner].captured):
		rescue_runner = _pick_rescuer(0)

func _ai_direction(i: int, step_distance: float) -> Vector2:
	var runner := runners[i]
	var slot := i % 3
	var home: Vector2 = BASES[runner.team]
	var enemy_base: Vector2 = BASES[1 - runner.team]
	var goal := enemy_base
	# Red keeps one defender. Blue uses the player's active command.
	var rescuing := i == rescue_runner and order == Order.RESCUE if runner.team == 0 else i == _pick_rescuer(1)
	var teammate := _nearest_caught(runner) if rescuing else null
	if teammate != null:
		goal = teammate.position
	elif (runner.team == 1 and slot == 0) or (runner.team == 0 and order in [Order.DEFEND, Order.RESCUE]):
		goal = home + Vector2(74 if runner.team == 0 else -74, (slot - 1) * 94)
		var nearest := 190.0
		for enemy in runners:
			var distance := enemy.position.distance_to(home)
			if can_tag(runner, enemy) and distance < nearest:
				nearest = distance
				goal = enemy.position
		# Touch home before starting another interception.
		if nearest >= 190.0 and elapsed - runner.fresh > 7.0 and not runner.at_home:
			goal = home
	elif absf(runner.position.x - enemy_base.x) > 155.0:
		goal = Vector2(enemy_base.x + (120 if runner.team == 1 else -120), 260 + (slot - 1) * 110)

	if runner.position.distance_to(goal) < 7.0: return Vector2.ZERO
	var offset := ground.next_waypoint(runner.position, goal) - runner.position
	return (offset / maxf(step_distance, 0.001)).limit_length()

func can_tag(tagger: Runner, target: Runner) -> bool:
	return tagger.team != target.team and not tagger.captured and not target.captured \
		and not target.at_home and target.roll <= 0.0 and target.protection <= 0.0 \
		and tagger.roll <= 0.0 and (tagger.at_home or tagger.fresh > target.fresh)

func _resolve_tags() -> void:
	for tagger in runners:
		for target in runners:
			if not can_tag(tagger, target) or tagger.position.distance_to(target.position) > TAG_RADIUS: continue
			if not Ground.clear(tagger.position, target.position, Ground.ROCK_RADIUS): continue
			target.captured = true
			target.moving = false
			target.sprint = 0.0
			var tag_spot := target.position
			_place_in_waiting_line(target)
			tags[tagger.team] += 1
			runner_tagged.emit(tagger, target, tag_spot)

func _place_in_waiting_line(target: Runner) -> void:
	var occupied := [false, false, false]
	for teammate in runners:
		if teammate.team == target.team and teammate.waiting_slot >= 0:
			occupied[teammate.waiting_slot] = true
	target.waiting_slot = occupied.find(false)
	var enemy_team := 1 - target.team
	var base: Vector2 = BASES[enemy_team]
	var inward := 1.0 if enemy_team == 0 else -1.0
	target.position = base + Vector2(inward * (47.0 + 51.0 * target.waiting_slot), 94.0)
	target.at_home = false

func has_caught_runners(team: int) -> bool:
	for runner in runners:
		if runner.team == team and runner.captured: return true
	return false

func _resolve_rescues() -> void:
	for runner in runners:
		if runner.captured: continue
		var teammate := _nearest_caught(runner)
		if teammate == null or runner.position.distance_to(teammate.position) > RESCUE_RADIUS: continue
		if not Ground.clear(runner.position, teammate.position, Ground.ROCK_RADIUS): continue
		teammate.captured = false
		teammate.waiting_slot = -1
		teammate.protection = 1.6
		teammate.fresh = runner.fresh
		if runner.team == 0: rescues += 1
		notice.emit("%s freed you!" % runner.title if teammate == runners[0] else "%s freed %s!" % [runner.title, teammate.title])

func _resolve_objectives() -> void:
	var captured_bases := [false, false]
	for runner in runners:
		if runner.captured: continue
		if runner.position.distance_to(BASES[1 - runner.team]) <= BASE_RADIUS:
			captured_bases[runner.team] = true

	var active := [0, 0]
	for runner in runners:
		if not runner.captured: active[runner.team] += 1
	if captured_bases[0] or captured_bases[1]:
		_finish(-1 if captured_bases[0] and captured_bases[1] else (0 if captured_bases[0] else 1))
	elif active[0] == 0 or active[1] == 0:
		_finish(1 if active[0] == 0 else 0)
	elif time_left <= 0.0:
		_finish(-1)

func _finish(team: int) -> void:
	winner = team
	finished.emit(team)
