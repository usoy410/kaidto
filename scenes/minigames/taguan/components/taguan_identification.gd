class_name TaguanIdentification
extends RefCounted

var coordinator: TaguanMatchCoordinator
var identified: Array[Node2D] = []
var cooldown := 0.0

func reset(owner_node: TaguanMatchCoordinator) -> void:
	coordinator = owner_node
	identified.clear()
	cooldown = 0.0

func available() -> bool:
	return coordinator != null and coordinator.phase == coordinator.MatchPhase.SEEKING and coordinator.taya == coordinator._find_player()

func unresolved(target: Node2D) -> bool:
	return is_instance_valid(target) and coordinator.hiders.has(target) and not coordinator.saved_hiders.has(target) and not coordinator.caught_hiders.has(target)

## Aim selects the visible unknown hider closest to the beam's center, then distance.
func aimed_target() -> Node2D:
	if not available() or cooldown > 0.0: return null
	var player := coordinator.taya as Player
	var best: Node2D
	var score := INF
	for target in coordinator.hiders:
		if not unresolved(target) or identified.has(target) or not PlayerSeekerSight.can_see(player,target): continue
		var offset := target.global_position - player.global_position
		var angle := player.flashlight.global_rotation if player.is_flashlight_on() else Direction8.to_angle(player.facing_direction)
		var candidate := absf(wrapf(offset.angle()-angle,-PI,PI)) * 1000.0 + offset.length()
		if candidate < score:
			score = candidate
			best = target
	return best

func submit(target: Node2D, guess: Node2D) -> bool:
	if not available() or cooldown > 0.0 or not unresolved(target) or not unresolved(guess): return false
	if identified.has(target) or not coordinator._seeker_can_see(target): return false
	if target != guess:
		cooldown = 2.0
		if coordinator.hud != null: coordinator.hud.update_chant("Hindi siya! Tingnang mabuti bago pangalanan.")
		return false
	identified.append(target)
	coordinator._on_taya_spotted_target(target)
	return true
