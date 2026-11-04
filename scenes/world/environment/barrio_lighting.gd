@tool
class_name BarrioLighting
extends Node

## Fixed lights and stealth share one stable, obstructed exposure calculation.
## Shadow budget and cosmetic effects never alter gameplay visibility.
@export var populate_map := true
var reduced_effects := OS.has_feature("mobile")
var lights: Array[BarrioLight] = []
var clock: DayNightCycle
var openings: Array[HouseLightOpening] = []
var elapsed := 0.0
var exposure_label: Label
var refresh := 0.0
var registry: BarrioLightRegistry
const SETTINGS := "user://environment.cfg"

func _ready() -> void:
	add_to_group("barrio_lighting")
	if not Engine.is_editor_hint():
		registry = BarrioLightRegistry.new()
		add_child(registry)
	clock = NodeUtils.find_day_night_cycle(self)
	var settings := ConfigFile.new()
	if settings.load(SETTINGS) == OK:
		reduced_effects = bool(settings.get_value("effects", "reduced", reduced_effects))
	call_deferred("_build")

func _build() -> void:
	if not populate_map: return
	var map := get_parent()
	if map == null: return
	if Engine.is_editor_hint():
		for child in map.get_children():
			if child is BarrioLight:
				child.queue_free()
		lights.clear()
		openings.clear()

	for house in get_tree().get_nodes_in_group("houses"):
		for child in house.get_children():
			if child is HouseLightOpening:
				child.build(house, self)
				openings.append(child)
	for point in VillagePaths.POSTS:
		_add_light(point, 190.0, "lane_pole_v001.png", 78.0, 8.0)
	_add_light(Vector2(-700, 205), 120.0, "kerosene_lantern_v001.png", 20.0)
	if Engine.is_editor_hint(): return

	var layer := CanvasLayer.new()
	add_child(layer)
	exposure_label = Label.new()
	exposure_label.position = Vector2(24, 150)
	exposure_label.add_theme_color_override("font_color", Color("f5dfad"))
	exposure_label.add_theme_color_override("font_shadow_color", Color("382219"))
	exposure_label.add_theme_constant_override("shadow_offset_x", 2)
	exposure_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(exposure_label)
	var effects := CheckButton.new()
	effects.text = "Gentle effects"
	effects.tooltip_text = "Fewer moving details and two shadow lights. Hiding rules stay the same."
	effects.position = Vector2(24, 184)
	effects.add_theme_color_override("font_color", Color("f5dfad"))
	effects.add_theme_color_override("font_shadow_color", Color("382219"))
	effects.add_theme_constant_override("shadow_offset_x", 2)
	effects.add_theme_constant_override("shadow_offset_y", 2)
	effects.button_pressed = reduced_effects
	effects.toggled.connect(func(value: bool):
		reduced_effects = value
		var settings := ConfigFile.new()
		settings.set_value("effects", "reduced", value)
		settings.save(SETTINGS))
	layer.add_child(effects)

func _add_light(at: Vector2, radius: float, artwork: String, height: float, col_radius: float = 0.0) -> void:
	var light := BarrioLight.new()
	light.name = artwork.get_basename().to_pascal_case() + str(lights.size())
	light.position = at
	light.z_index = 1
	light.radius = radius
	light.fixture_height = height
	light.collision_radius = col_radius
	light.bulb_offset = Vector2(-15, -25) if artwork.begins_with("lane_pole") else Vector2(0, 4)
	var path := "res://assets/sprites/environment/crayon/lighting/" + artwork
	if ResourceLoader.exists(path): light.fixture_texture = load(path)
	get_parent().add_child(light)
	lights.append(light)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	elapsed += delta
	if clock == null: return
	var hour := clock.current_hour
	var night_level := maxf(smoothstep(17.3, 18.4, hour), 1.0 - smoothstep(5.0, 6.5, hour))
	# Counting blackout must not be defeated by fixed light pools.
	var blackout := clock.ambient_color_override.a > 0.0
	for light in lights:
		light.update_light(night_level, elapsed)
		light.set_blackout(blackout)
	for opening in openings: opening.update_glow(night_level, blackout)
	var player := NodeUtils.find_player(self)
	if player != null:
		BarrioLightBudget.apply(get_parent(), lights, player, blackout, registry.nodes())
	refresh -= delta
	if refresh > 0.0: return
	refresh = 0.1
	_update_shadow_budget()
	var coord := NodeUtils.find_taguan_coordinator(self)
	if exposure_label != null:
		exposure_label.visible = coord != null and int(coord.phase) == 3 and player != null
		if exposure_label.visible:
			var value := exposure_at(player.global_position)
			exposure_label.text = "Lit" if value >= 0.6 else ("Dim" if value >= 0.25 else "Dark")

func exposure_at(point: Vector2) -> float:
	var strongest := 0.0
	for light in lights:
		strongest = maxf(strongest, light.exposure_at(point))
	return strongest

func _update_shadow_budget() -> void:
	var player := NodeUtils.find_player(self)
	if player == null: return
	var remaining := mini(2 if reduced_effects else 4,GraphicsProfile.shadow_limit())
	# Character beams have priority over nearby stationary lamps.
	var beams: Array[PointLight2D] = []
	for node in registry.nodes():
		if node.get_parent() is BarrioLight: continue
		if str(node.name).to_lower() != "flashlight":
			node.shadow_enabled = false
			continue
		beams.append(node)
	beams.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	for beam in beams:
		ShadowCompatibility.apply(beam,beam.enabled and beam.is_visible_in_tree() and remaining > 0 and GraphicsProfile.animate(beam))
		if beam.shadow_enabled: remaining -= 1
	var nearby := lights.duplicate()
	nearby.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	for light in nearby:
		ShadowCompatibility.apply(light.lamp,light.lamp.enabled and light.lamp.is_visible_in_tree() and remaining > 0 and light.global_position.distance_to(player.global_position) < 420.0)
		if light.lamp.shadow_enabled: remaining -= 1

static func for_character(character: Node) -> BarrioLighting:
	if not character.is_inside_tree(): return null
	return character.get_tree().get_first_node_in_group("barrio_lighting") as BarrioLighting

static func range_factor(character: Node2D) -> float:
	var service := for_character(character)
	if service == null or service.clock == null or not service.clock.is_night(): return 1.0
	return lerpf(0.75, 1.25, service.exposure_at(character.global_position))
