class_name PlaymateInteractor
extends Area2D

## Proximity interaction component for barrio playmates in Project Kaidto.
##
## Manages Player detection, [E] prompts, Tagalog dialogue speech bubbles,
## and triggering peer-to-peer invitations. Strictly <150 lines compliant.

signal playmate_invited(playmate: Node2D)
signal dialogue_spoken(text: String)

@onready var parent_playmate: Node2D = get_parent() as Node2D
@onready var prompt_badge: Label = $PromptBadge
@onready var dialogue_badge: Label = $DialogueBadge

var is_invited: bool = false:
	set(value):
		is_invited = value
		_update_prompt_text()

var _player_inside: Node2D = null
var _dialogue_tween: Tween


func _ready() -> void:
	_ensure_references()
	if prompt_badge != null: prompt_badge.visible = false
	if dialogue_badge != null: dialogue_badge.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _ensure_references() -> void:
	if parent_playmate == null: parent_playmate = get_parent() as Node2D
	if prompt_badge == null: prompt_badge = get_node_or_null("PromptBadge")
	if dialogue_badge == null: dialogue_badge = get_node_or_null("DialogueBadge")


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_inside = body
		if not body.interacted.is_connected(_on_player_interacted):
			body.interacted.connect(_on_player_interacted)
		_update_prompt_text()
		_show_prompt(true)


func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		if body.interacted.is_connected(_on_player_interacted):
			body.interacted.disconnect(_on_player_interacted)
		_player_inside = null
		_show_prompt(false)


func _on_player_interacted() -> void:
	if _player_inside != null:
		interact(_player_inside)


## Handles [E] / Interact input from player or fellow peer playmate.
func interact(actor: Node2D) -> void:
	_ensure_references()
	if not is_invited:
		is_invited = true
		show_dialogue(_get_acceptance_dialogue())
		playmate_invited.emit(parent_playmate)

		# Opportunity to run and excitedly invite another friend after dialogue
		if actor != null and (actor.is_in_group("player") or actor.name == "Player"):
			var wander: Node = parent_playmate.get_node_or_null("PlaymateWanderController")
			if wander != null and wander.has_method("try_invite_peer") and is_inside_tree() and get_tree() != null:
				get_tree().create_timer(2.0).timeout.connect(func() -> void:
					if is_instance_valid(wander) and randf() < 0.65:
						wander.try_invite_peer()
				)
	else:
		show_dialogue(_get_reminder_dialogue())

	_play_prompt_bounce()


func _get_acceptance_dialogue() -> String:
	var pname: String = parent_playmate.get("playmate_name") if parent_playmate != null else "Kalaro"
	match pname:
		"Jun-jun": return "Tara, Taguan tayo! Maghanap ka ng Base Tree!"
		"Carlo": return "Sige! Saan ang Base natin? Pupunta ako doon."
		"Maya": return "Sali ako! Magtatago ako nang maayos, huwag n'yo 'kong iwan!"
		_: return "Tara, laro tayo ng Taguan!"


func _get_reminder_dialogue() -> String:
	return "Pumili ka na ng Base Tree sa malaking puno!"


## Displays floating speech bubble above character head.
func show_dialogue(text: String, duration: float = 3.5) -> void:
	_ensure_references()
	if dialogue_badge == null: return
	dialogue_badge.text = text
	dialogue_badge.visible = true
	dialogue_badge.modulate.a = 1.0

	if _dialogue_tween and _dialogue_tween.is_valid():
		_dialogue_tween.kill()

	if is_inside_tree():
		_dialogue_tween = create_tween()
		if _dialogue_tween != null:
			_dialogue_tween.tween_interval(duration)
			_dialogue_tween.tween_property(dialogue_badge, "modulate:a", 0.0, 0.4)
			_dialogue_tween.chain().tween_callback(func() -> void: dialogue_badge.visible = false)

	dialogue_spoken.emit(text)


func _update_prompt_text() -> void:
	_ensure_references()
	if prompt_badge == null: return
	var pname: String = parent_playmate.get("playmate_name") if parent_playmate != null else "Kalaro"
	prompt_badge.text = "[E] Kausapin si %s" % pname if is_invited else "[E] Yayain si %s" % pname


func _show_prompt(visible_state: bool) -> void:
	_ensure_references()
	if prompt_badge != null: prompt_badge.visible = visible_state


func _play_prompt_bounce() -> void:
	if not is_inside_tree() or prompt_badge == null: return
	var tween := create_tween()
	if tween == null: return
	tween.tween_property(prompt_badge, "scale", Vector2(1.15, 1.15), 0.08)
	tween.tween_property(prompt_badge, "scale", Vector2.ONE, 0.12)
