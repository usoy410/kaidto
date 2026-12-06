extends Node2D

const Match = preload("res://scenes/minigames/agawan/agawan_match.gd")
const Ground = preload("res://scenes/minigames/agawan/agawan_ground.gd")
const CourtTiles = preload("res://scenes/minigames/court_tiles.gd")
const SIZE := Vector2(960, 520)
const TEAMS := [Color("286f9e"), Color("ae493c")]
const CHALK := Color("ffe9be")
const GRASS = preload("res://assets/sprites/environment/crayon/terrain/grass_v001.png")

const DIRT = preload("res://assets/sprites/environment/crayon/terrain/dirt_v001.png")
const TREE = preload("res://assets/sprites/environment/crayon/props/base_tree_v001.png")
const ROCK_ART := [
	preload("res://assets/sprites/environment/crayon/props/rock_mossy_v001.png"),
	preload("res://assets/sprites/environment/crayon/props/rock_cluster_v001.png"),
	preload("res://assets/sprites/environment/crayon/props/rock_angular_v001.png"),
]
const TAG_READY := Color("236441")
const TAG_THREAT := Color("a33227")

var match_state: Match
var barrio_ground := false
var sprites: Array[AnimatedSprite2D] = []
var animators: Array[PlayerAnimator] = []

func setup(state: Match, frames: Array[SpriteFrames]) -> void:
	match_state = state
	var actors := Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	for art in frames:
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = art
		sprite.animation = &"south_idle"
		sprite.play()
		# Frame art can vary in source resolution between residents and playmates.
		var first := art.get_frame_texture(&"south_idle", 0)
		sprite.scale = Vector2.ONE * 55.0 / first.get_height()
		sprite.offset = Vector2(0, -first.get_height() * 0.44)
		actors.add_child(sprite)
		sprites.append(sprite)
		var animator := PlayerAnimator.new()
		animator.setup(sprite)
		animators.append(animator)
	refresh()

func refresh() -> void:
	for i in sprites.size():
		var runner := match_state.runners[i]
		var sprite := sprites[i]
		sprite.position = runner.position
		var rolling := runner.roll > 0.0
		sprite.rotation = sin((1.0 - runner.roll / 0.34) * PI) * 1.4 * runner.facing.x if rolling else 0.0
		sprite.modulate.a = 0.67 if runner.captured else 1.0
		animators[i].update_animation(Direction8.from_vector(runner.facing), runner.moving, runner.sprint > 0.0, 1.0, 1.7, rolling)
	queue_redraw()

func _draw() -> void:
	if match_state == null: return
	if not barrio_ground:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("4b6947"))
		CourtTiles.draw(self, GRASS, Rect2(Vector2.ZERO, SIZE), Vector2(128, 64), Color("c2c491"))
	var field := Match.FIELD.grow(16)
	draw_rect(field, Color("ba875c"))
	draw_rect(field.grow(-5), Color("cb9a6e"))
	CourtTiles.draw(self, DIRT, field.grow(-5), Vector2(160, 80), Color(0.92, 0.82, 0.71, 0.45))
	for i in 54:
		var grain := Vector2(42 + (i * 83) % 874, 55 + (i * 47) % 412)
		draw_line(grain, grain + Vector2(9 + i % 8, 1), Color("d4ab7d"), 2.0, true)
	draw_rect(Match.FIELD, CHALK, false, 3.0)
	draw_dashed_line(Vector2(480, 60), Vector2(480, 460), CHALK, 3, 14)
	draw_arc(Vector2(480, 260), 50, 0, TAU, 48, CHALK, 2, true)
	for team in 2:
		_draw_base(team)
		_draw_cage(team)
	for i in Ground.ROCKS.size():
		var rock: Vector2 = Ground.ROCKS[i]
		draw_circle(rock, Ground.ROCK_RADIUS, Color("62453558"), true, -1.0, true)
		draw_arc(rock, Ground.ROCK_RADIUS, 0.0, TAU, 28, Color("6c513a"), 2.0, true)
		draw_texture_rect(ROCK_ART[i], Rect2(rock - Vector2(38, 37), Vector2(76, 51)), false)
	for i in match_state.runners.size():
		_draw_runner(match_state.runners[i], i == 0)

func _draw_base(team: int) -> void:
	var center: Vector2 = Match.BASES[team]
	var color: Color = TEAMS[team]
	draw_circle(center, Match.BASE_RADIUS, Color(color, 0.46), true, -1, true)
	draw_arc(center, Match.BASE_RADIUS, 0, TAU, 48, CHALK, 3, true)
	var tree_x := Match.FIELD.position.x - 4 if team == 0 else Match.FIELD.end.x + 4
	draw_texture_rect(TREE, Rect2(tree_x - 46, center.y - 122, 92, 130), false)
	var pole := center + Vector2(0, -64)
	draw_line(center + Vector2(0, -8), pole, Color("5e4233"), 4, true)
	draw_colored_polygon(PackedVector2Array([pole, pole + Vector2(36, 8), pole + Vector2(2, 22)]), color)
	_caption(center + Vector2(0, 80), "%s tree" % Match.TEAM_NAMES[team], 22, Color("4c3125"))

func _draw_cage(team: int) -> void:
	var center: Vector2 = Match.CAGES[team]
	var cage := Rect2(center - Vector2(36, 29), Vector2(72, 50))
	draw_rect(cage, Color(TEAMS[team], 0.30))
	draw_rect(cage, Color("634434"), false, 3)
	for i in range(1, 5):
		var bar := cage.position + Vector2(i * 14, 0)
		draw_line(bar, bar + Vector2(0, 50), Color("76523b"), 2, true)
	var contains_prisoners := match_state.has_prisoners(1 - team)
	if contains_prisoners:
		var rescue_color := Color("ffdc7b") if team == 1 else Color("f3b79f")
		draw_arc(center, Match.RESCUE_RADIUS, 0.0, TAU, 36, rescue_color, 4.0, true)
	var title := "%s jail" % Match.TEAM_NAMES[team]
	if team == 1 and contains_prisoners: title = "Rescue Blue here"
	_caption(center + Vector2(0, 55), title, 21, Color("4c3125"))

func _draw_runner(runner: Match.Runner, controlled: bool) -> void:
	var color: Color = TEAMS[runner.team]
	var at := runner.position
	draw_set_transform(at, 0.0, Vector2(1, 0.46))
	draw_circle(Vector2.ZERO, 19, Color("573a2c66"), true, -1, true)
	draw_arc(Vector2.ZERO, 18, 0, TAU, 32, color, 5, true)
	draw_set_transform(Vector2.ZERO)
	if runner.roll > 0.0:
		for i in 3:
			draw_arc(at - runner.facing * float(i * 8) + Vector2(0, -18), 17 + i * 4, 0.4, 3.5, 22, CHALK, 2, true)
	elif runner.sprint > 0.0 or (match_state.rally > 0.0 and runner.team == 0 and runner.moving):
		for i in 3:
			var trail := at - runner.facing * 18 + runner.facing.orthogonal() * (i - 1) * 8
			draw_line(trail, trail - runner.facing * (12 + i * 5), CHALK, 2, true)
	_caption(at + Vector2(0, 25), runner.title, 19, color)
	var player := match_state.runners[0]
	if runner.team != player.team and not runner.captured and not player.captured and at.distance_to(player.position) < 160.0 \
		and Ground.clear(at, player.position, Ground.ROCK_RADIUS):
		if match_state.can_tag(player, runner):
			_caption(at + Vector2(0, 44), "TAG", 17, TAG_READY)
		elif match_state.can_tag(runner, player):
			_caption(at + Vector2(0, 44), "DANGER", 17, TAG_THREAT)
	if controlled:
		var tip := at + Vector2(0, -57)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8,-11), tip + Vector2(8,-11)]), CHALK)

func _caption(at: Vector2, value: String, font_size: int, color: Color) -> void:
	var width := MenuStyle.FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := at - Vector2(width * 0.5, 0)
	draw_string_outline(MenuStyle.FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, CHALK)
	draw_string(MenuStyle.FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
