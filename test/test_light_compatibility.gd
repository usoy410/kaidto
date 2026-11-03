extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func run():
	var policy = root.get_node("LightCompatibility")
	check(policy.needs_probe("Android","Mali-G52 MC2"),"Confirmed GPU family receives calibration")
	check(policy.needs_probe("Android","","TB330XU"),"Confirmed tablet calibrates even before adapter name is available")
	check(not policy.needs_probe("Linux","Mali-G52 MC2"),"Desktop is unchanged")
	check(not policy.needs_probe("Android","Adreno 740"),"Other GPUs retain defaults")
	check(policy.choose(0.16,Vector2(0.16,0),Vector2(0.16,0)) == policy.Mode.PCF5,"Working PCF5 retained")
	check(policy.choose(0.16,Vector2.ZERO,Vector2(0.16,0)) == policy.Mode.HARD,"Hard shadows selected when PCF5 is black")
	check(policy.choose(0.16,Vector2.ZERO,Vector2.ZERO) == policy.Mode.UNSHADOWED,"Both broken shadow paths use the working plain beam")
	check(policy.choose(0.16,Vector2(0.16,0.16),Vector2(0.16,0.16)) == policy.Mode.UNSHADOWED,"Unoccluded pixels cannot masquerade as working shadows")
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame
	var player: Player = map.get_node("Player")
	var lighting: BarrioLighting = map.get_node("BarrioLighting")
	map.get_node("DayNightCycle").set_time(20)
	player.set_physics_process(false)
	for selected in [policy.Mode.UNSHADOWED,policy.Mode.HARD]:
		policy.mode = selected
		player.flashlight_ctrl.shadow_enabled = true
		player.set_flashlight_on(true)
		player.movement_ctrl.is_crouching = true
		player._update_animation(false)
		for frame in 30:
			await process_frame
			lighting._update_shadow_budget()
			check(player.is_flashlight_on() and player.flashlight.enabled,"Compatibility never changes power")
			check(player.get_node("HeldFlashlight").visible,"Powered crouch prop remains visible")
			for lamp in lighting.registry.nodes():
				if selected == policy.Mode.UNSHADOWED: check(not lamp.shadow_enabled,"Budget cannot re-enable unsupported shadows")
				elif lamp.shadow_enabled: check(lamp.shadow_filter == Light2D.SHADOW_FILTER_NONE,"Budget retains the selected hard-shadow filter")
		player.set_flashlight_on(false)
		check(not player.get_node("HeldFlashlight").visible,"OFF still hides crouch prop")
		player.flashlight_ctrl.locked = true
		player.toggle_flashlight()
		check(not player.is_flashlight_on(),"Fallback cannot bypass counting lock")
		player.flashlight_ctrl.locked = false
	# Visual fallback must not turn the seeker's beam into wall-penetrating sight.
	policy.mode = policy.Mode.UNSHADOWED
	player.position = Vector2(3000,3000)
	player.facing_direction = Direction8.FacingDirection.EAST
	player._update_flashlight_transform(0,true)
	player.set_flashlight_on(true)
	var target := Node2D.new()
	target.position = player.position + Vector2(100,0)
	map.add_child(target)
	var wall := StaticBody2D.new()
	wall.position = player.position + Vector2(50,0)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10,100)
	collider.shape = shape
	wall.add_child(collider)
	map.add_child(wall)
	await physics_frame
	await physics_frame
	check(not PlayerSeekerSight.can_see(player,target),"Unshadowed light cannot reveal a hider through a wall")
	wall.collision_layer = 0
	await physics_frame
	check(PlayerSeekerSight.can_see(player,target),"Unobstructed powered beam still permits sight")
	policy.mode = policy.Mode.PCF5
	map.free()
	print("LIGHT COMPATIBILITY: ",failures," failures")
	quit(1 if failures else 0)
