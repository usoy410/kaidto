extends Node2D

## Cosmetic motion and grounded shadows, independent of sight or physics.
var shadows: Array[Sprite2D] = []
var foliage_material: ShaderMaterial
var leaves: CPUParticles2D
var clock: DayNightCycle
var lighting: BarrioLighting
var refresh := 0.0

func _ready() -> void:
	clock = NodeUtils.find_day_night_cycle(self)
	lighting = get_parent().get_node("BarrioLighting")
	foliage_material = ShaderMaterial.new()
	foliage_material.shader = preload("res://scenes/world/environment/foliage_sway.gdshader")
	call_deferred("_build")

func _build() -> void:
	var map := get_parent()
	for node in map.get_node("Props").get_children():
		if node.name.begins_with("Tree") or node.name.begins_with("Coconut"):
			var sprite := node.get_node_or_null("Sprite2D") as Sprite2D
			if sprite != null: sprite.material = foliage_material
			_add_shadow(node, Vector2(95, 30))
	for house in get_tree().get_nodes_in_group("houses"):
		_add_shadow(house, Vector2(140, 40))
	_add_shadow(map.get_node("Player"), Vector2(20, 7))
	for kid in map.get_node("Playmates").get_children(): _add_shadow(kid, Vector2(20, 7))
	leaves = CPUParticles2D.new()
	leaves.position = Vector2(80, -85)
	leaves.z_index = 2
	leaves.amount = 8
	leaves.lifetime = 8.0
	leaves.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	leaves.emission_rect_extents = Vector2(120, 45)
	leaves.direction = Vector2(1, 1)
	leaves.spread = 35.0
	leaves.gravity = Vector2(0, 1)
	leaves.initial_velocity_min = 8.0
	leaves.initial_velocity_max = 16.0
	leaves.scale_amount_min = 2.0
	leaves.scale_amount_max = 3.0
	leaves.color = Color("c0a54d")
	add_child(leaves)

func _add_shadow(actor: Node2D, size: Vector2) -> void:
	var shadow := Sprite2D.new()
	shadow.texture = preload("res://scenes/world/environment/soft_light.tres")
	shadow.scale = size / 128.0
	shadow.z_index = -1
	actor.add_child(shadow)
	shadows.append(shadow)

func _process(delta: float) -> void:
	refresh -= delta
	if refresh > 0.0: return
	refresh = 0.1
	if clock == null: return
	var daylight := smoothstep(6.0, 8.0, clock.current_hour) * (1.0 - smoothstep(16.0, 18.0, clock.current_hour))
	var direction := lerpf(-0.65, 0.65, clampf((clock.current_hour - 7.0) / 10.0, 0.0, 1.0))
	for shadow in shadows:
		shadow.visible = GraphicsProfile.animate(shadow)
		if not shadow.visible: continue
		shadow.modulate = Color(0.19, 0.14, 0.10, 0.26 * daylight)
		shadow.position = Vector2(16.0 * direction, 3)
	foliage_material.set_shader_parameter("amount", 0.0 if lighting.reduced_effects or GraphicsProfile.selected == 0 else 1.4)
	if leaves != null: leaves.emitting = not lighting.reduced_effects and GraphicsProfile.selected > 0 and daylight > 0.1 and GraphicsProfile.animate(leaves)
