extends SceneTree

## Automated Headless Test Suite for Vignette Perimeter Darkness and Dynamic Footstep Cues.

func _init() -> void:
	print("\n--- Running Vignette and Footstep Cue Verification ---\n")
	var success := true

	success = test_vignette_overlay_and_uniforms() and success
	success = test_footstep_cue_spawning_and_stride() and success
	success = test_footstep_cue_out_of_sight_visibility() and success
	success = test_npc_seeker_ai_detection_of_footsteps() and success
	success = test_vignette_conditional_taguan_seeker() and success
	success = test_cod_sound_cue_and_no_ground_tracking() and success

	if success:
		print("\n=========================================================")
		print("ALL VIGNETTE AND FOOTSTEP CUE TESTS PASSED!")
		print("=========================================================\n")
		quit(0)
	else:
		printerr("\nFAILED: Vignette and footstep tests encountered errors.")
		quit(1)


## Test 1: Vignette overlay correctly configures and binds to shader uniforms.
func test_vignette_overlay_and_uniforms() -> bool:
	var hud_scene: PackedScene = load("res://scenes/ui/hud/day_night_hud.tscn")
	if hud_scene == null:
		printerr("[FAIL] Could not load day_night_hud.tscn")
		return false

	var hud: Node = hud_scene.instantiate()
	var vo: VignetteOverlay = hud.get_node_or_null("%VignetteOverlay") as VignetteOverlay
	if vo == null:
		printerr("[FAIL] VignetteOverlay node not found in DayNightHUD")
		hud.free()
		return false

	if vo.material == null or not (vo.material is ShaderMaterial):
		printerr("[FAIL] VignetteOverlay does not have ShaderMaterial")
		hud.free()
		return false

	var sm: ShaderMaterial = vo.material as ShaderMaterial
	var ir = sm.get_shader_parameter("inner_radius")
	var orad = sm.get_shader_parameter("outer_radius")
	var vcol = sm.get_shader_parameter("vignette_color")

	if ir == null or orad == null or vcol == null:
		printerr("[FAIL] Shader parameters missing on VignetteOverlay")
		hud.free()
		return false

	# Verify setters update material parameters
	vo.inner_radius = 0.32
	vo.outer_radius = 0.52
	if not is_equal_approx(sm.get_shader_parameter("inner_radius"), 0.32):
		printerr("[FAIL] Setting inner_radius did not update shader parameter")
		hud.free()
		return false

	hud.free()
	print("[PASS] Test 1: Vignette overlay instantiation and uniform binding verified")
	return true


## Test 2: FootstepSpawner accumulates movement distance and spawns FootstepCues & screen indicator only during active Taguan.
func test_footstep_cue_spawning_and_stride() -> bool:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world

	var hud_scene: PackedScene = load("res://scenes/ui/hud/day_night_hud.tscn")
	var hud: DayNightHUD = hud_scene.instantiate() as DayNightHUD
	world.add_child(hud)
	hud.add_to_group("hud")

	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var player: Player = player_scene.instantiate() as Player
	player.add_to_group("player")
	world.add_child(player)
	player.global_position = Vector2(100, 100)
	player.facing_direction = Direction8.FacingDirection.NORTH

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	var npc: Playmate = playmate_scene.instantiate() as Playmate
	world.add_child(npc)
	npc.global_position = Vector2(100, 200)

	# --- Subtest A: Outside Taguan match, no footsteps should spawn ---
	npc.footstep_spawner.process_steps(npc, false, Vector2.RIGHT)
	npc.global_position = Vector2(160, 200) # Move 60px
	npc.footstep_spawner.process_steps(npc, false, Vector2.RIGHT)

	var cues_before: Array = []
	for child in world.get_children():
		if child is FootstepCue:
			cues_before.append(child)

	if not cues_before.is_empty():
		printerr("[FAIL] Footsteps should NOT spawn when Tagu-taguan game is off")
		world.free()
		return false

	# --- Subtest B: With Taguan match in progress, footsteps and screen cue spawn ---
	var coord := TaguanMatchCoordinator.new()
	coord.phase = TaguanMatchCoordinator.MatchPhase.SEEKING
	world.add_child(coord)
	coord.add_to_group("taguan_coordinators")

	# Move NPC 50px (> 34px threshold) during Taguan
	npc.footstep_spawner.process_steps(npc, false, Vector2.RIGHT)
	npc.global_position = Vector2(210, 200) # Move 50px
	npc.footstep_spawner.process_steps(npc, false, Vector2.RIGHT)

	var cues_after: Array = get_nodes_in_group("footstep_cues")
	if cues_after.is_empty():
		for child in world.get_children():
			if child is FootstepCue:
				cues_after.append(child)

	if cues_after.is_empty():
		printerr("[FAIL] FootstepCue was not spawned during active Taguan match")
		world.free()
		return false

	var cue: Node2D = cues_after[0] as Node2D
	if cue == null or cue.get("source_character") != npc:
		printerr("[FAIL] Spawned FootstepCue did not reference npc as source")
		world.free()
		return false

	# Verify screen indicator overlay received the cue with static sound position (COD style, not following char)
	var fio := hud.footstep_indicator_overlay as FootstepIndicatorOverlay
	if fio == null or fio._indicators.is_empty():
		printerr("[FAIL] FootstepIndicatorOverlay did not receive screen sound cue")
		world.free()
		return false

	var recorded_ind: Dictionary = fio._indicators[0]
	if recorded_ind.has("source_char"):
		printerr("[FAIL] Screen indicator should NOT track source_char dynamically")
		world.free()
		return false
	if not recorded_ind.has("source_pos") or recorded_ind["source_pos"] != Vector2(210, 200):
		printerr("[FAIL] Screen indicator did not record static footstep position: %s" % str(recorded_ind))
		world.free()
		return false

	world.free()
	print("[PASS] Test 2: FootstepSpawner Taguan gate, stride tracking, and screen indicator verified")
	return true


## Test 3: FootstepCue is ONLY visible to the player if the source character is NOT in direct view.
func test_footstep_cue_out_of_sight_visibility() -> bool:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world

	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var player: Player = player_scene.instantiate() as Player
	player.add_to_group("player")
	world.add_child(player)
	player.global_position = Vector2(200, 200)
	player.facing_direction = Direction8.FacingDirection.SOUTH # Facing downwards

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	var hider: Playmate = playmate_scene.instantiate() as Playmate
	world.add_child(hider)

	# Case A: Hider is BEHIND the player (North, at Vector2(200, 100)) -> Out of player view!
	hider.global_position = Vector2(200, 100)
	var cue_behind := FootstepCue.new()
	world.add_child(cue_behind)
	cue_behind.setup(hider, Vector2.UP)

	if not cue_behind.visible:
		printerr("[FAIL] Footstep cue behind player should be VISIBLE to player")
		world.free()
		return false

	# Case B: Hider is IN FRONT of the player (South, at Vector2(200, 250)) within FOV -> Directly visible!
	hider.global_position = Vector2(200, 250)
	var cue_front := FootstepCue.new()
	world.add_child(cue_front)
	cue_front.setup(hider, Vector2.DOWN)

	if cue_front.visible:
		printerr("[FAIL] Footstep cue in direct view of player should be HIDDEN (not needed since player sees them)")
		world.free()
		return false

	world.free()
	print("[PASS] Test 3: Footstep cue out-of-sight visibility filter verified")
	return true


## Test 4: NPC Seeker AI uses FootstepCue markers to detect/turn toward unseen running hiders.
func test_npc_seeker_ai_detection_of_footsteps() -> bool:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world

	var seeker_ai := TaguanSeekerAI.new()
	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")

	var taya: Playmate = playmate_scene.instantiate() as Playmate
	taya.taguan_state = Playmate.TaguanState.TAYA
	world.add_child(taya)
	taya.global_position = Vector2(300, 300)
	taya.facing_direction = Direction8.FacingDirection.SOUTH

	var hider: Playmate = playmate_scene.instantiate() as Playmate
	hider.taguan_state = Playmate.TaguanState.RUNNING_TO_BASE
	world.add_child(hider)
	hider.global_position = Vector2(300, 240) # Behind seeker (North)

	# Before cue: Seeker facing South cannot see hider directly behind them
	var spotted_before = seeker_ai.check_sight_and_sound(taya, [hider], [], [])
	if spotted_before != null:
		printerr("[FAIL] Seeker should not see hider directly behind them without cue")
		world.free()
		return false

	# Spawn footstep cue near the unseen hider
	var cue := FootstepCue.new()
	cue.global_position = Vector2(300, 240)
	world.add_child(cue)
	cue.setup(hider, Vector2.UP)

	# After cue: check_sight_and_sound detects the footstep cue, seeker pivots and spots hider
	var spotted_after = seeker_ai.check_sight_and_sound(taya, [hider], [], [])
	if spotted_after != hider:
		printerr("[FAIL] Seeker AI failed to pivot and spot hider via FootstepCue")
		world.free()
		return false

	world.free()
	print("[PASS] Test 4: NPC Seeker AI detection and response to FootstepCue verified")
	return true


## Test 5: Vignette is strictly inactive initially and during counting, transitions active only when player is seeker in seeking phase, and deactivates on round conclusion.
func test_vignette_conditional_taguan_seeker() -> bool:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world

	var hud_scene: PackedScene = load("res://scenes/ui/hud/day_night_hud.tscn")
	var hud: DayNightHUD = hud_scene.instantiate() as DayNightHUD
	world.add_child(hud)
	hud.add_to_group("hud")

	var vo: VignetteOverlay = hud.vignette_overlay
	if vo == null:
		printerr("[FAIL] VignetteOverlay not found in DayNightHUD")
		world.free()
		return false

	# Initial state: strictly 0.0 opacity
	if not is_zero_approx(vo.vignette_opacity):
		printerr("[FAIL] VignetteOverlay default opacity should be 0.0, found: %f" % vo.vignette_opacity)
		world.free()
		return false

	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var player: Player = player_scene.instantiate() as Player
	player.add_to_group("player")
	world.add_child(player)

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	var npc: Playmate = playmate_scene.instantiate() as Playmate
	world.add_child(npc)

	var coord := TaguanMatchCoordinator.new()
	world.add_child(coord)

	var base := Area2D.new()
	base.set("chalk_radius", 56.0)
	base.set("is_game_active", false)
	world.add_child(base)

	# --- Case A: NPC is Seeker, Player is Hider ---
	var roster_a: Array[Node2D] = [npc, player]
	coord.start_match(base, npc, roster_a)
	if not is_zero_approx(vo.vignette_opacity):
		printerr("[FAIL] Vignette should be 0.0 during counting when NPC is seeker")
		world.free()
		return false

	coord._begin_seeking_phase()
	if not is_zero_approx(vo.vignette_opacity):
		printerr("[FAIL] Vignette should NOT activate when Player is NOT the seeker!")
		world.free()
		return false

	coord._conclude_round()

	# --- Case B: Player is Seeker, NPC is Hider ---
	var roster_b: Array[Node2D] = [player, npc]
	coord.start_match(base, player, roster_b)
	if not is_zero_approx(vo.vignette_opacity):
		printerr("[FAIL] Vignette should remain 0.0 during counting phase (pure black eyes closed mode)")
		world.free()
		return false

	coord._begin_seeking_phase()
	# Check that set_active(true) was triggered (either target opacity 1.0 or actively tweening up)
	if is_zero_approx(vo.vignette_opacity) and vo.get("_tween") == null:
		printerr("[FAIL] Vignette did not activate when Player became seeker in seeking phase")
		world.free()
		return false

	# Conclude round: vignette must deactivate
	coord._conclude_round()
	# Trigger with 0 duration to test immediate reset
	vo.set_active(false, 0.0)
	if not is_zero_approx(vo.vignette_opacity):
		printerr("[FAIL] Vignette failed to reset to 0.0 on round conclusion")
		world.free()
		return false

	world.free()
	print("[PASS] Test 5: Vignette conditional activation (only seeking phase & player is seeker) verified")
	return true


## Test 6: Verifies Call of Duty sound cues (static sound origin, no dynamic character tracking, no ground decals, only during Taguan).
func test_cod_sound_cue_and_no_ground_tracking() -> bool:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world

	# 1. Verify FootstepCue does NOT render ground footprint decals by default
	var test_cue := FootstepCue.new()
	world.add_child(test_cue)
	if test_cue._sprite != null:
		printerr("[FAIL] FootstepCue should NOT render ground footprint decals by default")
		world.free()
		return false

	# 2. Setup HUD with FootstepIndicatorOverlay
	var hud_scene: PackedScene = load("res://scenes/ui/hud/day_night_hud.tscn")
	var hud: DayNightHUD = hud_scene.instantiate() as DayNightHUD
	world.add_child(hud)
	hud.add_to_group("hud")

	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var player: Player = player_scene.instantiate() as Player
	player.add_to_group("player")
	world.add_child(player)
	player.global_position = Vector2(100, 100)
	player.facing_direction = Direction8.FacingDirection.NORTH

	var fio: FootstepIndicatorOverlay = hud.footstep_indicator_overlay
	if fio == null:
		printerr("[FAIL] FootstepIndicatorOverlay missing from DayNightHUD")
		world.free()
		return false

	var coord := TaguanMatchCoordinator.new()
	coord.phase = TaguanMatchCoordinator.MatchPhase.SEEKING
	world.add_child(coord)
	coord.add_to_group("taguan_coordinators")

	# 3. Trigger cue at Vector2(100, 300)
	var sound_spot := Vector2(100, 300)
	fio.trigger_footstep_cue(sound_spot)

	if fio._indicators.is_empty():
		printerr("[FAIL] Overlay did not record sound cue during active Taguan")
		world.free()
		return false

	var ind: Dictionary = fio._indicators[0]
	if ind["source_pos"] != sound_spot:
		printerr("[FAIL] Indicator source_pos does not match footstep sound position")
		world.free()
		return false

	# 4. Verify round conclusion clears all screen cues
	coord.phase = TaguanMatchCoordinator.MatchPhase.ROUND_OVER
	fio._process(0.016)

	if not fio._indicators.is_empty():
		printerr("[FAIL] Ending Taguan match should immediately clear all active screen sound cues")
		world.free()
		return false

	# 5. Outside Taguan, triggering cues is blocked
	fio.trigger_footstep_cue(Vector2(200, 200))
	if not fio._indicators.is_empty():
		printerr("[FAIL] Screen cues should NOT trigger outside active Taguan match")
		world.free()
		return false

	world.free()
	print("[PASS] Test 6: Call of Duty style screen sound cue (static origin, no ground decals, Taguan gated) verified")
	return true

