extends Node

## Resolves one outing through returning home or being escorted home by the Tanod.
signal outing_ended(was_caught: bool)
## Explicit references keep home selection independent of NPC house assignments.
@export var home_path: NodePath = NodePath("../House4")
@export var home_radius := 52.0
var _resolving := false
@onready var player: CharacterBody2D = get_node("../Player")
@onready var cycle: DayNightCycle = get_node("../DayNightCycle")
@onready var tanod: TanodPatrol = get_node("../Tanod")
@onready var home: House = get_node(home_path)
@onready var coordinator: TaguanMatchCoordinator = get_node("../TaguanMatchCoordinator")
@onready var hud: DayNightHUD = get_node("../DayNightHUD")
var _sign: Label


func _ready() -> void:
	tanod.target = player
	tanod.player_caught.connect(_on_caught)
	player.interacted.connect(_on_interacted)
	_sign = Label.new()
	_sign.position = home.door_offset + Vector2(-100, 12)
	_sign.size.x = 200
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.text = "Bahay mo"
	home.add_child(_sign)


func _physics_process(_delta: float) -> void:
	# Match menus lock movement; pause patrol fairly until play resumes.
	var choosing := coordinator.phase in [TaguanMatchCoordinator.MatchPhase.MAIBA_TAYA, TaguanMatchCoordinator.MatchPhase.SETUP, TaguanMatchCoordinator.MatchPhase.ROUND_OVER]
	tanod.set_on_duty(cycle.is_curfew_active and not _resolving and not choosing)
	var near_home := player.global_position.distance_to(home.get_front_door_position()) <= home_radius
	_sign.text = "[E] Umuwi / Magpahinga" if near_home and cycle.is_curfew_active else "Bahay mo"


func _on_interacted() -> void:
	if cycle.is_curfew_active and player.global_position.distance_to(home.get_front_door_position()) <= home_radius:
		_finish_outing(false)


func _on_caught() -> void:
	if cycle.is_curfew_active:
		_finish_outing(true)


## Returns control next afternoon without introducing permanent moral penalties yet.
func _finish_outing(was_caught: bool) -> void:
	if _resolving:
		return
	_resolving = true
	tanod.set_on_duty(false)
	coordinator.cancel_match()
	player.velocity = Vector2.ZERO
	player.global_position = home.get_front_door_position()
	# Before dawn, midnight has already advanced the day counter.
	if cycle.current_hour >= cycle.curfew_hour:
		cycle.current_day += 1
		cycle.day_tick.emit(cycle.current_day)
	player.set_running_mode(false)
	player.movement_ctrl.is_crouching = false
	player.movement_ctrl.stamina.reset()
	for kid in get_tree().get_nodes_in_group("playmates"):
		kid.navigator.stamina.reset()
	cycle.set_fast_forward(false)
	cycle.set_time(13.0)
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()
	var title := "Inihatid ka ng Tanod" if was_caught else "Nakauwi nang ligtas!"
	var subtitle := "Gabi na, uwi na tayo. Bukas na ulit maglaro." if was_caught else "Nagpahinga ka na. Bagong hapon, bagong laro!"
	hud.show_notification(title, subtitle, 6.0)
	outing_ended.emit(was_caught)
	_resolving = false
