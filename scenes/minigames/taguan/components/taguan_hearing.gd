class_name TaguanHearing
extends RefCounted

## Investigate emitted noise positions, never a silently moving target's live location.
var _heard: Dictionary = {}
var _next_dialogue := 0


func reset() -> void:
	_heard.clear()
	_next_dialogue = 0


func investigate(taya: Node2D, hiders: Array[Node2D], saved: Array[Node2D], caught: Array[Node2D]) -> Node2D:
	var cues: Array = []
	if taya.is_inside_tree(): cues = taya.get_tree().get_nodes_in_group("footstep_cues")
	elif taya.get_parent() != null:
		for child in taya.get_parent().get_children():
			if child.is_in_group("footstep_cues"): cues.append(child)
	cues.reverse()
	for cue in cues:
		if not is_instance_valid(cue): continue
		var source: Node2D = cue.source_character
		if not is_instance_valid(source) or not hiders.has(source) or saved.has(source) or caught.has(source): continue
		if taya.global_position.distance_to(cue.global_position) > cue.hearing_radius: continue
		var id: int = cue.get_instance_id()
		if _heard.has(id): continue
		_heard[id] = true
		if _heard.size() > 64: _heard.erase(_heard.keys()[0])
		taya.facing_direction = Direction8.from_vector(cue.global_position - taya.global_position)
		if taya.vision_cone != null: taya.vision_cone.align_to_direction(taya.facing_direction)
		var interactor := taya.get_node_or_null("PlaymateInteractor")
		if interactor != null and Time.get_ticks_msec() >= _next_dialogue:
			interactor.show_dialogue("May narinig ako!")
			_next_dialogue = Time.get_ticks_msec() + 1500
		if taya.vision_cone != null and taya.vision_cone.can_see_target(source): return source
		taya.move_to(cue.global_position, false)
		break
	return null
