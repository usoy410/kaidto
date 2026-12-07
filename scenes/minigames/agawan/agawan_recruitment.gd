extends Node
## Starts a court with the shared barrio party while exploration is paused.

const Screen = preload("res://scenes/minigames/agawan/agawan_screen.gd")
const PresoScreen = preload("res://scenes/minigames/tumbang/preso_screen.gd")
const PresoMatch = preload("res://scenes/minigames/tumbang/preso_match.gd")

@export var tumbang := false

@onready var world := get_parent()
@onready var player: Player = world.get_node("Player")
@onready var taguan: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
@onready var party: PartyCompanions = world.get_node("PartyCompanions")

var totals := {"cooperation": 0, "respect": 0}
var court_screen: CanvasLayer
@onready var game_name := "Tumbang Preso" if tumbang else "Agawan Base"
@onready var minimum_players := PresoMatch.MIN_PLAYERS if tumbang else PartyCompanions.MAX_PLAYERS

func _ready() -> void:
	if tumbang: totals = {"honesty": 0, "fair_play": 0, "sportsmanship": 0}

func is_ready() -> bool:
	return party.members().size() + 1 >= minimum_players

func start_problem() -> String:
	if not is_ready():
		return "%d/%d players ready. Invite more friends to play." % [party.members().size() + 1, minimum_players]
	var other_game := world.get_node("AgawanRecruitment" if tumbang else "TumbangRecruitment")
	if is_instance_valid(court_screen) or is_instance_valid(other_game.court_screen) or taguan.phase != TaguanMatchCoordinator.MatchPhase.IDLE:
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
	for member in party.members():
		names.append(_title(member))
		frames.append(member.animated_sprite.sprite_frames if member is Playmate else member.animation_frames)
	court_screen = PresoScreen.new() if tumbang else Screen.new()
	get_tree().root.add_child(court_screen)
	court_screen.returned.connect(_return_to_barrio, CONNECT_ONE_SHOT)
	court_screen.completed.connect(_award)
	court_screen.setup(names, frames, false)
	get_tree().paused = true

func _return_to_barrio(ended: bool) -> void:
	court_screen = null
	if ended: party.disband()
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
