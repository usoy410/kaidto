class_name TaguanSeries
extends RefCounted

## Keeps match history independent of the round roster, which Save All can clear.
var participants: Array[Node2D] = []
var round_limit := 3
var round_number := 0
var first_caught: Node2D
var next_seeker: Node2D
var results: Array[Dictionary] = []

## Only supported match lengths are accepted; the default is three rounds.
func begin(players: Array[Node2D], rounds: int = 3) -> void:
	clear()
	participants = players.duplicate()
	round_limit = 5 if rounds == 5 else 3
	round_number = 1

func clear() -> void:
	participants.clear()
	results.clear()
	round_number = 0
	first_caught = null
	next_seeker = null

## Spotting is not a catch. Later captures and Save All never replace this record.
func record_catch(actor: Node2D) -> void:
	if first_caught == null and participants.has(actor):
		first_caught = actor

## Store display names, so results remain readable even if characters later leave.
func finish(seeker: Node2D, saved: int, caught: int) -> void:
	next_seeker = first_caught if is_instance_valid(first_caught) else seeker
	results.append({"round": round_number, "seeker": MaibaTayaLogic._get_name(seeker),
		"saved": saved, "caught": caught, "next": MaibaTayaLogic._get_name(next_seeker)})

func is_complete() -> bool:
	return round_number >= round_limit

func advance() -> void:
	round_number += 1
	first_caught = null
