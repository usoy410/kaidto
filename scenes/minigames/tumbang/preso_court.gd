extends Node2D

const Match = preload("res://scenes/minigames/tumbang/preso_match.gd")
const CourtTiles = preload("res://scenes/minigames/court_tiles.gd")
const SIZE := Vector2(960, 520)
const INK := Color("614331")
const OBJECTIVE := Color("fff29b")
const CHALK := Color("ffeac7")
const SLIPPER_COLORS: Array[Color] = [
	Color("fff29b"), Color("5cbdac"), Color("9fbaff"),
	Color("f7a5af"), Color("f2ba78"), Color("d6adef"),
]
const GRASS = preload("res://assets/sprites/environment/crayon/terrain/grass_v001.png")

var game: Match
var sprites: Array[AnimatedSprite2D] = []
var animators: Array[PlayerAnimator] = []
var aim := Vector2.ZERO
var ground_bounds := Rect2(Vector2.ZERO, SIZE)

func setup(state: Match, art: Array[SpriteFrames]) -> void:
	game = state
	var actors := Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	for frames in art:
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = frames
		sprite.animation = &"south_idle"
		sprite.play()
		var texture := frames.get_frame_texture(&"south_idle", 0)
		sprite.scale = Vector2.ONE * 62.0 / texture.get_height()
		sprite.offset.y = -texture.get_height() * 0.45
		actors.add_child(sprite)
		sprites.append(sprite)
		var animator := PlayerAnimator.new()
		animator.setup(sprite)
		animators.append(animator)
	update_actors()

func update_actors() -> void:
	for i in sprites.size():
		var actor := game.runners[i]
		var sprite := sprites[i]
		sprite.position = actor.position
		sprite.rotation = sin(actor.roll / 0.30 * PI) * 1.65 * actor.facing.x
		animators[i].update_animation(Direction8.from_vector(actor.facing), actor.moving, actor.dash > 0.0, 1.0, 1.65, actor.roll > 0.0)
	queue_redraw()

func fit_ground(viewport_size: Vector2) -> void:
	ground_bounds = CourtTiles.visible_ground(self, viewport_size)
	queue_redraw()

func _draw() -> void:
	if game == null: return
	draw_rect(ground_bounds, Color("527048"))
	CourtTiles.draw(self, GRASS, ground_bounds, Vector2(128, 64), Color("b6c38c"))
	draw_rect(Match.FIELD.grow(12), Color("ae7c55"))
	draw_rect(Match.FIELD, Color("cf9e6f"))
	draw_rect(Rect2(44, Match.LINE, 872, Match.FIELD.end.y - Match.LINE), Color("b4b779"))
	for i in 60:
		var p := Vector2(49 + (i * 113) % 858, 62 + (i * 67) % 395)
		draw_line(p, p + Vector2(5 + i % 12, 1), Color("fff0cf38"), 2, true)
	draw_rect(Match.FIELD, CHALK, false, 2)
	var return_ready := game.phase == Match.Phase.PLAY and game.is_returning(0)
	draw_dashed_line(Vector2(44, Match.LINE), Vector2(916, Match.LINE), OBJECTIVE if return_ready else CHALK, 6 if return_ready else 4, 15)
	draw_circle(Match.CAN, Match.CAN_ZONE_RADIUS, Color("a77c54"), true, -1, true)
	draw_arc(Match.CAN, Match.CAN_ZONE_RADIUS, 0, TAU, 40, CHALK, 3, true)
	_draw_can(game.can_position, game.can_state != Match.CanState.FALLEN)
	if game.can_reset > 0.0:
		draw_arc(game.can_position, 28, -PI / 2, -PI / 2 + TAU * game.can_reset / Match.RESET_TIME, 32, Color("397061"), 4, true)

	for i in game.runners.size():
		var carried := 0
		for pamato in game.runners[i].slippers:
			if pamato.state == Match.SlipperState.GROUND:
				draw_circle(pamato.position, 10, Color("5e423751"), true, -1, true)
				if i == 0:
					draw_arc(pamato.position, 19, 0, TAU, 28, OBJECTIVE, 3, true)
				_draw_slipper(pamato.position, 0.35, SLIPPER_COLORS[i])
			elif pamato.state == Match.SlipperState.CARRIED:
				_draw_slipper(game.runners[i].position + Vector2(18, -10 - carried * 10), 0.35, SLIPPER_COLORS[i])
				carried += 1
	if game.airborne != null:
		draw_circle(game.airborne.position, 10, Color("5e423751"), true, -1, true)
		_draw_slipper(game.airborne.position - Vector2(0, game.height), game.flight_time * 18.0, SLIPPER_COLORS[game.thrower])
	elif game.thrower >= 0 and game.can_throw(game.thrower):
		_draw_slipper(game.runners[game.thrower].position + Vector2(20, -15), 0.35, SLIPPER_COLORS[game.thrower])

	if not aim.is_zero_approx() and game.can_throw(0):
		var start := game.runners[0].position
		var end := game.landing(aim)
		for i in range(1, 13):
			var progress := i / 12.0
			draw_circle(Match.flight_position(start, end, progress) - Vector2(0, Match.arc_height(progress)), 3, CHALK, true, -1, true)
		draw_arc(end, 13, 0, TAU, 24, CHALK, 2, true)

	for i in game.runners.size():
		var actor := game.runners[i]
		var color := Color("a34c39") if i == game.taya else SLIPPER_COLORS[i]
		if game.taya == 0 and game.can_tag(i):
			draw_arc(actor.position, 24, 0, TAU, 32, OBJECTIVE, 3, true)
		draw_set_transform(actor.position, 0, Vector2(1, 0.42))
		draw_circle(Vector2.ZERO, 20, Color("5e423760"), true, -1, true)
		draw_arc(Vector2.ZERO, 19, 0, TAU, 32, color, 4, true)
		draw_set_transform(Vector2.ZERO)
		if i == 0:
			var tip := actor.position - Vector2(0, 65)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8,-11), tip + Vector2(8,-11)]), CHALK)
		if actor.dash > 0.0 or actor.roll > 0.0:
			for trail in 3:
				var p := actor.position - actor.facing * 22 + actor.facing.orthogonal() * (trail - 1) * 9
				draw_line(p, p - actor.facing * (11 + trail * 5), CHALK, 2, true)

func _draw_can(at: Vector2, upright: bool) -> void:
	draw_set_transform(at - Vector2(0, 9 if upright else 2), 0 if upright else 1.22)
	draw_rect(Rect2(-10, -14, 20, 25), Color("526b68"))
	draw_rect(Rect2(-8, -13, 16, 21), Color("b8c4ad"))
	for band in [-7, 0, 7]:
		draw_line(Vector2(-9, band), Vector2(9, band), Color("6c837b"), 2)
	draw_set_transform(at - Vector2(0, 9 if upright else 2) + Vector2(0, -13).rotated(0 if upright else 1.22), 0 if upright else 1.22, Vector2(1, 0.42))
	draw_circle(Vector2.ZERO, 10, Color("d5d8bb"), true, -1, true)
	draw_arc(Vector2.ZERO, 10, 0, TAU, 24, Color("526b68"), 2, true)
	draw_set_transform(Vector2.ZERO)

func _draw_slipper(at: Vector2, angle: float, color: Color) -> void:
	draw_set_transform(at, angle)
	draw_line(Vector2(-11, 0), Vector2(9, 0), INK, 10, true)
	draw_line(Vector2(-10, -1), Vector2(9, -1), color, 7, true)
	draw_polyline(PackedVector2Array([Vector2(0, -4), Vector2(5, -1), Vector2(0, 3)]), Color("426c69"), 2, true)
	draw_set_transform(Vector2.ZERO)
