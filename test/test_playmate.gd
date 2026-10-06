extends SceneTree

## Automated Headless Test Suite for Playmate NPC (Project Kaidto)
##
## Validates scene instantiation, archetype presets (Jun-jun, Carlo, Maya),
## CanvasItem color modulation, 8-directional steering, and Taguan stealth states.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")


func _init() -> void:
	print("\n--- Running Playmate NPC Verification ---\n")

	# 1. Scene Loading & Hierarchy inside a 2D World Container
	var world := Node2D.new()
	root.add_child(world)

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	assert(playmate_scene != null, "Failed to load res://scenes/characters/npc/playmate.tscn")
	var playmate: Node = playmate_scene.instantiate()
	world.add_child(playmate)
	playmate._ready()

	assert(playmate.get_node_or_null("AnimatedSprite2D") != null, "AnimatedSprite2D child node not found")
	assert(playmate.get_node_or_null("CollisionShape2D") != null, "CollisionShape2D child node not found")
	assert(playmate.get_node_or_null("Nametag") != null, "Nametag child node not found")
	assert(playmate.y_sort_enabled == true, "Playmate root must have y_sort_enabled = true")
	print("[PASS] Test 1: Playmate scene loading and node hierarchy verified")

	# 2. Archetype Presets & Modulate Application
	# Test Jun-jun (Default)
	playmate.archetype = PlaymateScript.Archetype.JUN_JUN
	assert(playmate.playmate_name == "Jun-jun", "Jun-jun name mismatch")
	assert(playmate.nametag_label.text == "Jun-jun", "Nametag label text mismatch")
	assert(playmate.animated_sprite.modulate == Color(1.2, 0.65, 0.45, 1.0), "Jun-jun modulate color mismatch")
	assert(playmate.sprint_speed == 210.0, "Jun-jun sprint speed mismatch")

	# Test Carlo
	playmate.archetype = PlaymateScript.Archetype.CARLO
	assert(playmate.playmate_name == "Carlo", "Carlo name mismatch")
	assert(playmate.nametag_label.text == "Carlo", "Carlo nametag label text mismatch")
	assert(playmate.animated_sprite.modulate == Color(0.55, 0.85, 1.15, 1.0), "Carlo modulate color mismatch")
	assert(playmate.sprint_speed == 195.0, "Carlo sprint speed mismatch")

	# Test Maya
	playmate.archetype = PlaymateScript.Archetype.MAYA
	assert(playmate.playmate_name == "Maya", "Maya name mismatch")
	assert(playmate.nametag_label.text == "Maya", "Maya nametag label text mismatch")
	assert(playmate.animated_sprite.modulate == Color(0.75, 1.1, 0.75, 1.0), "Maya modulate color mismatch")
	assert(playmate.sprint_speed == 175.0, "Maya sprint speed mismatch")

	# Test Custom Modulate
	playmate.archetype = PlaymateScript.Archetype.CUSTOM
	playmate.playmate_name = "Tikboy"
	playmate.playmate_color = Color(1.0, 0.2, 0.8, 1.0)
	assert(playmate.animated_sprite.modulate == Color(1.0, 0.2, 0.8, 1.0), "Custom modulate color mismatch")
	print("[PASS] Test 2: Archetype presets, color modulation, and nametags verified")

	# 3. Steering & 8-Directional Navigation
	playmate.global_position = Vector2.ZERO
	playmate.move_to(Vector2(200, 0), true) # Move East sprinting
	assert(playmate.has_target == true, "move_to did not enable has_target")
	assert(playmate.is_sprinting == true, "move_to did not set is_sprinting")

	# Simulate physics tick
	playmate._process_navigation(0.1)
	assert(playmate.facing_direction == Direction8.FacingDirection.EAST, "Facing direction should be EAST")
	assert(playmate.velocity.x > 0.0, "Velocity should move towards the target on X axis")

	# Simulate arrival
	playmate.global_position = Vector2(195, 0)
	var reached_signal := [false]
	playmate.reached_target.connect(func(_pos: Vector2) -> void: reached_signal[0] = true)
	playmate._process_navigation(0.1)
	assert(reached_signal[0] == true, "reached_target signal not emitted upon arrival")
	assert(playmate.has_target == false, "has_target should be false upon arrival")
	assert(playmate.velocity == Vector2.ZERO, "Velocity should be zero upon arrival")
	print("[PASS] Test 3: Autonomous steering, arrival detection, and Direction8 facing verified")

	# 4. Concealment & Stealth
	var concealment_signal := [false]
	playmate.concealment_changed.connect(func(_val: bool) -> void: concealment_signal[0] = true)
	playmate.set_concealed(true)
	assert(playmate.is_hidden == true, "Playmate should be hidden")
	assert(concealment_signal[0] == true, "concealment_changed signal not emitted")
	print("[PASS] Test 4: Concealment states and stealth feedback verified")

	# 5. Taguan State Transitions
	var state_signal := [false]
	playmate.taguan_state_changed.connect(func(_state: PlaymateScript.TaguanState) -> void: state_signal[0] = true)
	playmate.taguan_state = PlaymateScript.TaguanState.HIDING
	assert(playmate.taguan_state == PlaymateScript.TaguanState.HIDING, "taguan_state not updated")
	assert(state_signal[0] == true, "taguan_state_changed signal not emitted")
	print("[PASS] Test 5: Taguan minigame lifecycle state transitions verified")

	world.queue_free()
	print("\n=========================================================")
	print("ALL PLAYMATE NPC TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)
