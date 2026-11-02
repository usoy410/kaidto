class_name TaguanHiderVisibility
extends RefCounted

## Masks whole hiders (including labels and lights) without stopping their AI.
const Sight = preload("res://scenes/minigames/taguan/components/player_seeker_sight.gd")
const REVEAL_SECONDS := 0.12
var _originals: Dictionary = {}
var _revealed: Dictionary = {}
var _tweens: Dictionary = {}


## Hiding is immediate; revealing fades in without leaving a silhouette behind.
func update(player: Node2D, hiders: Array[Node2D], restricted: bool, counting: bool, identified: Array[Node2D] = []) -> void:
	for previous in _originals.keys():
		if not restricted or not hiders.has(previous):
			_restore(previous)
	if not restricted:
		return
	for hider in hiders:
		if not is_instance_valid(hider) or hider == player:
			continue
		if not _originals.has(hider):
			_originals[hider] = {"visible": hider.visible, "alpha": hider.modulate.a, "nametag": hider.get_node("Nametag").visible if hider.has_node("Nametag") else false}
		if hider.has_node("Nametag"): hider.get_node("Nametag").visible = _originals[hider].nametag and identified.has(hider)
		var revealed := not counting and Sight.can_see(player, hider)
		if _revealed.has(hider) and _revealed[hider] == revealed:
			continue
		_revealed[hider] = revealed
		_kill_tween(hider)
		if not revealed:
			hider.visible = false
		else:
			hider.visible = _originals[hider].visible
			hider.modulate.a = 0.0
			var tween := hider.create_tween()
			tween.tween_property(hider, "modulate:a", _originals[hider].alpha, REVEAL_SECONDS)
			_tweens[hider] = tween


## Restore only state owned by this controller, including on scene cancellation.
func restore_all() -> void:
	for hider in _originals.keys():
		_restore(hider)


func _restore(hider) -> void:
	_kill_tween(hider)
	if is_instance_valid(hider):
		hider.visible = _originals[hider].visible
		hider.modulate.a = _originals[hider].alpha
		if hider.has_node("Nametag"): hider.get_node("Nametag").visible = _originals[hider].nametag
	_originals.erase(hider)
	_revealed.erase(hider)


func _kill_tween(hider) -> void:
	if _tweens.has(hider):
		var tween: Tween = _tweens[hider]
		if tween.is_valid(): tween.kill()
		_tweens.erase(hider)
