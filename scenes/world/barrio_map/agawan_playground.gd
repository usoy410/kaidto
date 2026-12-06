extends Node2D
## The walkable barrio playground and its match entrance.

const Court = preload("res://scenes/minigames/agawan/agawan_court.gd")
const Match = preload("res://scenes/minigames/agawan/agawan_match.gd")
const Ground = preload("res://scenes/minigames/agawan/agawan_ground.gd")
const COURT_SCALE := 1.22
const ENTRY := Vector2(0, 231) * COURT_SCALE
const REACH := 56.0
const TRAILHEAD := Vector2(152, -110)

@onready var recruiter := get_parent().get_node("AgawanRecruitment")
@onready var hud: DayNightHUD = get_parent().get_node("DayNightHUD")

func _ready() -> void:
	var layout := Court.new()
	layout.match_state = Match.new()
	layout.barrio_ground = true
	layout.show_behind_parent = true
	layout.scale = Vector2.ONE * COURT_SCALE
	layout.position = -Court.SIZE * COURT_SCALE * 0.5
	add_child(layout)
	# Match the same boulder footprints used by runners in the dedicated match.
	var rocks := StaticBody2D.new()
	rocks.collision_layer = 1
	rocks.collision_mask = 0
	add_child(rocks)
	var shape := CircleShape2D.new()
	shape.radius = Ground.ROCK_RADIUS * COURT_SCALE
	for point: Vector2 in Ground.ROCKS:
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = layout.position + point * COURT_SCALE
		rocks.add_child(collider)

func _draw() -> void:
	_draw_sign(ENTRY, "Agawan Base", "Interact")
	_draw_sign(to_local(TRAILHEAD), "Agawan Base", "↑ North clearing")

func _draw_sign(at: Vector2, title: String, subtitle: String) -> void:
	var sign := Rect2(at - Vector2(83, 24), Vector2(166, 46))
	draw_style_box(MenuStyle.panel(), sign)
	_sign_text(title, 22, at + Vector2(0, -4))
	_sign_text(subtitle, 17, at + Vector2(0, 14))

func _sign_text(value: String, font_size: int, at: Vector2) -> void:
	var width := MenuStyle.FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(MenuStyle.FONT, at - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, MenuStyle.INK)

func try_interact(player: Player) -> bool:
	if player.global_position.distance_to(to_global(ENTRY)) > REACH: return false
	if not recruiter.start_match():
		hud.show_notification("Agawan Base", recruiter.start_problem())
	return true
