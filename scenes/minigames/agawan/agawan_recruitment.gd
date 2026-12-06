extends Node
## The barrio owns the roster. The court runs while exploration is paused.

const Screen = preload("res://scenes/minigames/agawan/agawan_screen.gd")
const PresoScreen = preload("res://scenes/minigames/tumbang/preso_screen.gd")

@export var tumbang := false

@onready var world := get_parent()
@onready var player: Player = world.get_node("Player")
@onready var taguan: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")

var roster: Array[Node2D] = []
var totals := {"cooperation": 0, "respect": 0}
var court_screen: CanvasLayer
@onready var game_name := "Tumbang Preso" if tumbang else "Agawan Base"
@onready var party_size := 3 if tumbang else 6

func _ready() -> void:
	if tumbang: totals = {"honesty": 0, "fair_play": 0, "sportsmanship": 0}

func accepts(actor: Node2D) -> bool:
	return actor is Playmate or (not tumbang and actor is BarrioResident and actor.agawan_playmate)

func is_ready() -> bool:
	return roster.size() + 1 == party_size

func invite(actor: Node2D) -> void:
	if is_ready() or not accepts(actor) or roster.has(actor): return
	roster.append(actor)
	if actor is Playmate: actor.interactor.show_dialogue("Tara, %s tayo!" % game_name)
	else: actor.speak("Sali ako!")

func start_problem() -> String:
	if not is_ready():
		return "%d/%d players ready. Invite more players from the Play menu." % [roster.size() + 1, party_size]
	if is_instance_valid(court_screen) or taguan.phase != TaguanMatchCoordinator.MatchPhase.IDLE:
		return "Finish the current game first."
	return ""

func start_match(from_menu := false) -> bool:
	if not start_problem().is_empty() or (get_tree().paused and not from_menu): return false
	_open_court()
	return true

func _title(actor: Node2D) -> String:
	return actor.playmate_name if actor is Playmate else actor.greeting_name

func _open_court() -> void:
	var names: Array[String] = ["Kaidto" if tumbang else "You"]
	var frames: Array[SpriteFrames] = [player.get_node("AnimatedSprite2D").sprite_frames]
	for member in roster:
		names.append(_title(member))
		frames.append(member.animated_sprite.sprite_frames if member is Playmate else member.animation_frames)
	court_screen = PresoScreen.new() if tumbang else Screen.new()
	get_tree().root.add_child(court_screen)
	court_screen.returned.connect(_return_to_barrio, CONNECT_ONE_SHOT)
	court_screen.completed.connect(_award, CONNECT_ONE_SHOT)
	court_screen.setup(names, frames, false)
	get_tree().paused = true

func _return_to_barrio() -> void:
	court_screen = null
	get_tree().paused = false

func _award(reward: Dictionary) -> void:
	for key in totals:
		totals[key] += reward.get(key, 0)
	var session := get_node_or_null("/root/GameSession")
	if session != null and session.world == world: session.save_now()

func _exit_tree() -> void:
	if is_instance_valid(court_screen):
		court_screen.queue_free()
		get_tree().paused = false
