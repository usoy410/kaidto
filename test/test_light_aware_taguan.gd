extends SceneTree
class Actor extends Node2D:
	var is_crouching := false
	var is_hidden := false
	var flashlight_on := false
	var flashlight_equipped := false
	var facing_direction = Direction8.FacingDirection.EAST
class MatchStub extends Node:
	var phase := 3
	var taya: Node2D
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func run():
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var clock := DayNightCycle.new()
	clock.name = "DayNightCycle"
	world.add_child(clock)
	clock.is_paused = true
	clock.set_time(20.0)
	var service := BarrioLighting.new()
	service.populate_map = false
	world.add_child(service)
	service.set_process(false)
	var light := BarrioLight.new()
	world.add_child(light)
	service.lights.append(light)
	var seeker := Actor.new()
	var target := Actor.new()
	world.add_child(seeker)
	world.add_child(target)
	target.position = Vector2(130, 0)
	light.position = target.position
	light.update_light(1.0, 0.0)
	await physics_frame
	check(PlayerSeekerSight.can_see(seeker, target), "Lamp-lit hider visible without flashlight")
	seeker.facing_direction = Direction8.FacingDirection.WEST
	check(not PlayerSeekerSight.can_see(seeker, target), "Ambient light still obeys facing")
	seeker.facing_direction = Direction8.FacingDirection.EAST
	light.update_light(0.0, 0.0)
	check(not PlayerSeekerSight.can_see(seeker, target), "Dark distant hider needs flashlight")
	seeker.flashlight_on = true
	seeker.flashlight_equipped = true
	target.position.x = 190.0
	check(not PlayerSeekerSight.can_see(seeker, target), "Dark beam range is 180")
	light.position = target.position
	light.update_light(1.0, 0.0)
	check(PlayerSeekerSight.can_see(seeker, target), "Lit beam range is 300")
	target.is_crouching = true
	check(not PlayerSeekerSight.can_see(seeker, target), "Crouch applied after exposure: 180")
	target.is_crouching = false
	var before := service.exposure_at(target.position)
	service.reduced_effects = true
	check(is_equal_approx(before, service.exposure_at(target.position)), "Quality setting does not change exposure")
	var second := BarrioLight.new()
	second.position = target.position + Vector2(90, 0)
	world.add_child(second)
	second.update_light(1.0, 0.0)
	service.lights.append(second)
	check(is_equal_approx(service.exposure_at(target.position), 1.0), "Overlapping pools use strongest, not sum")
	var match_stub := MatchStub.new()
	world.add_child(match_stub)
	match_stub.add_to_group("taguan_coordinators")
	match_stub.taya = seeker
	var cone := SeekerVisionCone.new()
	seeker.add_child(cone)
	cone.set_physics_process(false)
	light.update_light(0.0, 0.0)
	second.update_light(0.0, 0.0)
	check(not cone.can_see_target(target), "Active NPC Taguan seeker has shorter dark range")
	light.update_light(1.0, 0.0)
	check(cone.can_see_target(target), "Active NPC seeker sees farther in lamp light")
	target.is_crouching = true
	check(not cone.can_see_target(target), "NPC light range retains crouch reduction")
	target.is_crouching = false
	match_stub.taya = null
	light.update_light(0.0, 0.0)
	check(cone.can_see_target(target), "Non-Taguan sight retains its original range")
	clock.set_time(13.0)
	check(is_equal_approx(BarrioLighting.range_factor(target), 1.0), "Day sight unaffected")
	target.position = Vector2(-30, 0)
	seeker.flashlight_on = false
	check(PlayerSeekerSight.can_see(seeker, target), "Near radius independent of light and direction")
	target.is_hidden = true
	check(not PlayerSeekerSight.can_see(seeker, target), "Light never bypasses bush concealment")
	world.free()
	print("LIGHT-AWARE TAGUAN: ", failures, " failures")
	quit(1 if failures else 0)
