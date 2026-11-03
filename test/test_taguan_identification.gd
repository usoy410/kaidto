extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func freeze(node: Node):
	node.set_physics_process(false)
	for child in node.get_children(): freeze(child)
func run():
	root.size = Vector2i(1080,720)
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var player: Player = load("res://scenes/characters/player/player.tscn").instantiate()
	var kid: Playmate = load("res://scenes/characters/npc/playmate.tscn").instantiate()
	var other: Playmate = load("res://scenes/characters/npc/playmate.tscn").instantiate()
	var coord: TaguanMatchCoordinator = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn").instantiate()
	var base := Area2D.new()
	base.position = Vector2(-500,-500)
	for actor in [player,kid,other,base,coord]: world.add_child(actor)
	await process_frame
	freeze(world)
	coord.start_match(base,player,[player,kid,other])
	player.toggle_flashlight()
	player.set_flashlight_on(true)
	player.flashlight_on = true
	check(player.flashlight_ctrl.locked and not player.is_flashlight_on() and not player.flashlight.enabled, "Counting blocks toggle, setter and light output")
	player.get_node("HeldFlashlight").sync_pose()
	check(not player.get_node("HeldFlashlight").visible, "Counting hides the held flashlight")
	coord._begin_seeking_phase()
	player.set_flashlight_on(true)
	check(not player.flashlight_ctrl.locked and player.is_flashlight_on(), "Seeking unlocks flashlight")
	player.position = Vector2.ZERO
	kid.position = Vector2(30,0)
	other.position = Vector2(300,300)
	player.facing_direction = Direction8.FacingDirection.EAST
	player._update_flashlight_transform(0.0,true)
	await physics_frame
	coord._process_seeking_phase(0.0)
	check(coord.spotted_hiders.is_empty() and coord.caught_hiders.is_empty(), "Sight and contact cannot bypass identification")
	coord._update_hider_visibility()
	check(not kid.nametag_label.visible, "Unknown hider's name is concealed")
	check(coord.identification.aimed_target() == kid, "Aim selects visible hider")
	check(not coord.identification.submit(kid,other), "Wrong portrait cannot identify target")
	check(coord.identification.cooldown > 0.0 and coord.spotted_hiders.is_empty(), "Wrong guesses have a cooldown")
	coord.identification.cooldown = 0.0
	var ui: TaguanIdentifyControl = coord.get_node("CanvasLayer/IdentifyControl")
	ui._process(0.0)
	check(ui.action is ActionButton and ui.action.size == Vector2(76,76),"Identify uses matching action button")
	var mouse_down := InputEventMouseButton.new()
	mouse_down.button_index = MOUSE_BUTTON_LEFT
	mouse_down.pressed = true
	ui._on_action_input(mouse_down)
	await process_frame
	await process_frame
	ui._process(0.0)
	check(ui.popup.visible and ui.cards.size() == 2, "Holding Identify opens all unresolved portraits")
	check(ui.popup.get_global_rect().end.y <= 475, "Picker stays above crouch and flashlight controls")
	check(ui.popup.size.y <= 84 and ui.popup.size.x <= 140, "Face picker is compact without instruction panel")
	for card in ui.cards:
		var portrait: TextureRect = card.get_child(0).get_child(0)
		check(portrait.texture is AtlasTexture and portrait.texture.region.size.y < portrait.texture.atlas.get_height() * 0.6, "Portrait crops the head from existing art")
		check(card.find_children("*", "Label", true, false).size() == 1, "Only the character name is shown")
	check(coord.hud.get_node("RoundLabel").text == "Round 1/3", "Round has its own top label")
	check(coord.hud.status_label.text.contains("\nTaya:"), "Status is stacked and names the seeker")
	coord.hud._process(6.0)
	check(not coord.hud.banner_panel.visible, "Seeking announcements clear after a short interval")
	ui.release_at(Vector2(-10,-10))
	check(coord.spotted_hiders.is_empty() and not ui.popup.visible, "Release outside cancels")
	ui.begin(-1)
	kid.position = Vector2(1000,1000)
	ui._process(0.0)
	check(ui.pointer == -2 and not ui.popup.visible, "Losing sight cancels the pending guess")
	kid.position = Vector2(30,0)
	ui.begin(0)
	await process_frame
	await process_frame
	ui._process(0.0)
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.pressed = false
	touch.position = ui.cards[0].get_global_rect().get_center()
	ui._input(touch)
	check(ui.pointer == 0, "Other finger cannot submit the drag")
	touch.index = 0
	ui._input(touch)
	check(coord.identification.identified.has(kid) and coord.spotted_hiders.has(kid), "Release over correct portrait starts chase")
	check(coord.caught_hiders.is_empty(), "Identification alone is not a catch")
	coord.tag_hider_directly(kid)
	check(coord.caught_hiders.has(kid), "Identified hider can be tagged at contact")
	coord.cancel_match()
	check(coord.identification.identified.is_empty() and not player.flashlight_ctrl.locked, "Cancel resets guesses and flashlight lock")
	coord.start_match(base,player,[player,kid,other])
	coord.cancel_match()
	check(not player.flashlight_ctrl.locked, "Cancelling during counting releases lock")
	coord.start_match(base,kid,[kid,player,other])
	player.set_flashlight_on(true)
	check(player.is_flashlight_on(), "Hider may use flashlight while NPC counts")
	check(not kid.vision_cone.show_visual_cone, "NPC has no duplicate visible sensing cone")
	coord.cancel_match()
	world.free()
	await process_frame
	print("TAGUAN IDENTIFICATION: ",failures," failures")
	quit(1 if failures else 0)
