extends RefCounted
## Simulation in court coordinates. The view and input adapter share these rules.

signal notice(text: String)
signal finished(winner: int)

enum Order { ATTACK, DEFEND, RESCUE }

const FIELD := Rect2(48, 58, 864, 404)
const BASES := [Vector2(105, 260), Vector2(855, 260)]
const CAGES := [Vector2(130, 122), Vector2(830, 398)]
const BASE_RADIUS := 42.0
const TAG_RADIUS := 27.0
const RESCUE_RADIUS := 40.0
const DURATION := 300.0
const SPEED := 151.0
const TEAM_NAMES := ["Blue", "Red"]

class Runner:
	var title: String
	var team: int
	var position: Vector2
	var facing := Vector2.RIGHT
	var moving := false
	var at_home := true
	var fresh := 0.0
	var captured := false
	var protection := 0.0
	var sprint := 0.0
	var roll := 0.0
	var sprint_cooldown := 0.0
	var roll_cooldown := 0.0

var runners: Array[Runner] = []
var elapsed := 0.0
var time_left := DURATION
var order := Order.ATTACK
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
		runner.position = BASES[runner.team] + Vector2(0, (i % 3 - 1) * 23)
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
	order = next_order
	if rally_cooldown <= 0.0 and not runners[0].captured:
		rally = 3.0
		rally_cooldown = 14.0
		notice.emit("%s! Team Rally gives Blue a speed boost." % Order.keys()[order].capitalize())
	else:
		notice.emit("%s! Blue teammates have your order." % Order.keys()[order].capitalize())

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
		var direction := input.limit_length() if i == 0 else _ai_direction(i)
		if runner.roll > 0.0: direction = runner.facing
		runner.moving = direction.length_squared() > 0.01
		if not runner.moving: continue
		runner.facing = direction.normalized()
		var speed := SPEED if i == 0 else (112.0 if runner.team == 0 else 123.0)
		if rally > 0.0 and runner.team == 0: speed *= 1.24
		if runner.sprint > 0.0: speed *= 1.64
		if runner.roll > 0.0: speed *= 2.05
		var next := runner.position + direction * speed * delta
		runner.position = next.clamp(FIELD.position, FIELD.end)
		var home := runner.position.distance_to(BASES[runner.team]) <= BASE_RADIUS
		if runner.at_home and not home: runner.fresh = elapsed
		runner.at_home = home
	_resolve_tags()
	_resolve_objectives()

func _ai_direction(i: int) -> Vector2:
	var runner := runners[i]
	var slot := i % 3
	var home: Vector2 = BASES[runner.team]
	var enemy_base: Vector2 = BASES[1 - runner.team]
	var jail: Vector2 = CAGES[1 - runner.team]
	var prisoner := false
	for teammate in runners:
		if teammate.team == runner.team and teammate.captured:
			prisoner = true
			break
	var goal := enemy_base
	# Red keeps one defender. Blue uses the player's active command.
	if prisoner and ((runner.team == 1 and slot == 2) or (runner.team == 0 and order == Order.RESCUE)):
		goal = jail
	elif (runner.team == 1 and slot == 0) or (runner.team == 0 and order == Order.DEFEND):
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
	return runner.position.direction_to(goal)

func can_tag(tagger: Runner, target: Runner) -> bool:
	return tagger.team != target.team and not tagger.captured and not target.captured \
		and not target.at_home and target.roll <= 0.0 and target.protection <= 0.0 \
		and tagger.roll <= 0.0 and (tagger.at_home or tagger.fresh > target.fresh)

func _resolve_tags() -> void:
	for tagger in runners:
		for target in runners:
			if not can_tag(tagger, target) or tagger.position.distance_to(target.position) > TAG_RADIUS: continue
			target.captured = true
			target.moving = false
			target.position = CAGES[tagger.team] + Vector2((runners.find(target) % 3 - 1) * 20, 0)
			tags[tagger.team] += 1
			if target == runners[0]:
				notice.emit("Taya! Wait for Blue to rescue you. Use the Rescue command.")
			else:
				notice.emit("%s tagged %s." % [tagger.title, target.title])

func _resolve_objectives() -> void:
	var captured_bases := [false, false]
	for runner in runners:
		if runner.captured: continue
		if runner.position.distance_to(CAGES[1 - runner.team]) <= RESCUE_RADIUS:
			for teammate in runners:
				if teammate.team != runner.team or not teammate.captured: continue
				teammate.captured = false
				teammate.protection = 1.6
				teammate.fresh = runner.fresh
				if runner.team == 0: rescues += 1
				notice.emit("%s rescued %s!" % [runner.title, teammate.title])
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
