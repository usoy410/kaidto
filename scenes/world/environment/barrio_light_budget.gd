class_name BarrioLightBudget
extends RefCounted

## Canvas items accept a limited number of 2D lights, including non-shadow lights.
## Keep character beams/fill lights and spend the remaining slots on nearby pools.
## Exposure and fixture emission stay independent of this cosmetic rendering budget.
const MAX_RENDERED_LIGHTS := 14

static func apply(map: Node, lights: Array[BarrioLight], player: Player, blackout: bool, nodes: Array[Node] = []) -> void:
	var fixed: Array[PointLight2D] = []
	for light in lights:
		fixed.append(light.lamp)
	var used := 0
	if nodes.is_empty(): nodes = map.find_children("*", "PointLight2D", true, false)
	for node in nodes:
		if not fixed.has(node) and node.enabled and node.is_visible_in_tree():
			used += 1
	# Reserve a slot even while the player's beam is off, avoiding a toggle flash.
	if not player.flashlight.enabled:
		used += 1
	var remaining := maxi(0, MAX_RENDERED_LIGHTS - used)
	var nearby := lights.duplicate()
	nearby.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	for light in nearby:
		var in_view := not GraphicsProfile.adaptive_active or GraphicsProfile.near_camera(light,light.radius+160)
		var render_pool: bool = in_view and not blackout and light.lamp.enabled and remaining > 0
		light.lamp.visible = render_pool
		if render_pool:
			remaining -= 1
