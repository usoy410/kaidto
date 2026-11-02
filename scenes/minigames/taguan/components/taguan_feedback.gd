extends Node

## Persistent player guidance and short NPC reactions distinguish sight from capture.
var coordinator: TaguanMatchCoordinator
var rescued_by_friend := false
var reacting: Array[Node2D] = []

func _ready() -> void:
	coordinator = get_parent()
	coordinator.match_started.connect(_on_started)
	coordinator.seeking_started.connect(_refresh)
	coordinator.hider_spotted.connect(_on_spotted)
	coordinator.hider_caught.connect(_on_caught)
	coordinator.hider_saved.connect(_on_saved)
	coordinator.match_concluded.connect(func(_saved, _caught): reset())
	coordinator.match_cancelled.connect(reset)

func _on_started(_base, _seeker) -> void:
	reset()
	_refresh()

func _on_spotted(_seeker, hider) -> void:
	_react(hider, "Nakita ako! Takbo sa base!")
	_refresh()

func _on_caught(hider) -> void:
	_react(hider, "Ako ang susunod na taya!" if coordinator.series.first_caught == hider else "Ay, nahuli ako!")
	_refresh()

func _on_saved(hider, save_all: bool) -> void:
	var player := coordinator._find_player()
	if save_all and hider != player and coordinator.saved_hiders.has(player):
		rescued_by_friend = true
		coordinator._notify_hud("SAVE ALL!", "Nailigtas ka ng kalaro mo!")
	elif hider == player:
		coordinator._notify_hud("Ligtas ka!", "Nakaabot ka sa base!")
	_react(hider, "Save all! Ligtas na tayo!" if save_all else "Save! Nakaabot ako!")
	_refresh()

## Concealed NPC dialogue must never reveal a location to the player seeker.
func _react(actor: Node2D, text: String) -> void:
	if not actor.is_visible_in_tree(): return
	var interactor = actor.get_node_or_null("PlaymateInteractor")
	if interactor != null:
		interactor.show_dialogue(text, 2.0)
		if not reacting.has(actor): reacting.append(actor)

## This line persists when other characters' events replace the main chant banner.
func _refresh() -> void:
	var player := coordinator._find_player()
	var message := ""
	if player == null or coordinator.hud == null: return
	if coordinator.phase == coordinator.MatchPhase.COUNTING:
		message = "Ikaw ang taya — pumikit at magbilang." if player == coordinator.taya else "Magtago habang nagbibilang ang taya."
	elif player == coordinator.taya:
		message = "Itutok, kilalanin, saka hulihin — hold Identify at i-drag sa larawan."
	elif coordinator.caught_hiders.has(player):
		message = "HULI KA — hintayin ang pagtatapos ng round."
	elif coordinator.saved_hiders.has(player):
		message = "LIGTAS KA — nailigtas ka ng kalaro!" if rescued_by_friend else "LIGTAS KA — nakaabot ka sa base!"
	elif coordinator.spotted_hiders.has(player):
		message = "NAKITA KA — hindi pa huli! Takbo sa base!"
	else:
		message = "Magtago o maunang makarating sa base."
	if coordinator.series.first_caught == player:
		message += " Ikaw ang susunod na taya."
	coordinator.hud.update_guidance(message)

## Clear owned reactions on cancellation and between rounds, including their tweens.
func reset() -> void:
	rescued_by_friend = false
	for actor in reacting:
		if is_instance_valid(actor):
			var interactor = actor.get_node_or_null("PlaymateInteractor")
			if interactor != null: interactor.clear_dialogue()
	reacting.clear()
	if coordinator.hud != null: coordinator.hud.update_guidance("")
