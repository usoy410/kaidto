extends Control

## Isolated GPU comparison, accessible only from debug-build settings.
const BEAM = preload("res://assets/sprites/characters/player/flashlight.png")
var lamps: Array[PointLight2D] = []
var fillers: Array[PointLight2D] = []
var isolated_delta := Vector2.ZERO
var crowded_delta := Vector2.ZERO
var preview: SubViewport
var result: Label
var run_button: Button
var running := false
var report := ""

func _ready() -> void:
	get_window().content_scale_size = Vector2i(1080,720)
	var paper := ColorRect.new()
	paper.color = MenuStyle.PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 30
	column.offset_top = 20
	column.offset_right = -30
	column.offset_bottom = -20
	column.add_theme_constant_override("separation",12)
	add_child(column)
	column.add_child(MenuStyle.label("Flashlight graphics test",30))
	var build := str(ProjectSettings.get_setting("application/config/version",""))
	if build.is_empty(): build = "local checkout"
	var device := "%s · %s %s · %s\nGodot %s · Build %s" % [OS.get_model_name(), OS.get_name(), OS.get_version(), RenderingServer.get_video_adapter_name(), Engine.get_version_info().string, build]
	device += "\n" + ShadowCompatibility.summary
	var info := MenuStyle.label(device,18)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(info)
	column.add_child(MenuStyle.label("Left: no shadows     Center: PCF5 shadows     Right: texture reference",20))
	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(930,280)
	column.add_child(container)
	preview = SubViewport.new()
	preview.size = Vector2i(930,280)
	preview.disable_3d = true
	preview.world_2d = World2D.new()
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(preview)
	var floor := Polygon2D.new()
	floor.polygon = PackedVector2Array([Vector2.ZERO,Vector2(930,0),Vector2(930,280),Vector2(0,280)])
	floor.color = Color(0.3,0.3,0.3)
	preview.add_child(floor)
	var darkness := CanvasModulate.new()
	darkness.color = Color(0.2,0.2,0.2)
	preview.add_child(darkness)
	for x in [20,330]:
		var lamp := PointLight2D.new()
		lamp.position = Vector2(x,130)
		lamp.texture = BEAM
		lamp.offset = Vector2(138.5,9)
		lamp.color = Color(1,0.94,0.78)
		lamp.shadow_enabled = x == 330
		lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		preview.add_child(lamp)
		lamps.append(lamp)
	# Match the village cap: two test lamps plus twelve low-energy fixed pools.
	for i in 12:
		var filler := PointLight2D.new()
		filler.texture = BEAM
		filler.position = Vector2(158 if i % 2 == 0 else 468,139)
		filler.energy = 0.02
		filler.enabled = false
		preview.add_child(filler)
		fillers.append(filler)
	var blocker := LightOccluder2D.new()
	blocker.position = Vector2(510,160)
	blocker.occluder = OccluderPolygon2D.new()
	blocker.occluder.polygon = PackedVector2Array([Vector2.ZERO,Vector2(20,0),Vector2(20,50),Vector2(0,50)])
	preview.add_child(blocker)
	var reference := Sprite2D.new()
	reference.texture = BEAM
	reference.position = Vector2(640,130)
	reference.offset = Vector2(138.5,9)
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	reference.material = material
	preview.add_child(reference)
	result = MenuStyle.label("Run the test, then send a screenshot or copy the report.",20)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(result)
	var row := HBoxContainer.new()
	column.add_child(row)
	run_button = MenuStyle.button("Run test")
	run_button.pressed.connect(func(): run_test(device))
	row.add_child(run_button)
	var copy := MenuStyle.button("Copy report")
	copy.pressed.connect(func(): DisplayServer.clipboard_set(report if not report.is_empty() else device))
	row.add_child(copy)
	var back := MenuStyle.button("Back to menu")
	back.pressed.connect(func(): get_tree().change_scene_to_file(GameSession.MENU))
	row.add_child(back)

func sample(image: Image, x: int) -> float:
	var total := 0.0
	for y in range(130,150):
		for px in range(x,x+20):
			var pixel := image.get_pixel(px,y)
			total += (pixel.r+pixel.g+pixel.b)/3.0
	return total/400.0

func measure_pair() -> Vector2:
	for lamp in lamps: lamp.enabled = false
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var off := preview.get_texture().get_image()
	for lamp in lamps: lamp.enabled = true
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	var on := preview.get_texture().get_image()
	return Vector2(sample(on,130)-sample(off,130),sample(on,440)-sample(off,440))

func run_test(device: String) -> void:
	if running: return
	running = true
	run_button.disabled = true
	for filler in fillers: filler.enabled = false
	result.text = "Measuring isolated beams…"
	isolated_delta = await measure_pair()
	for filler in fillers: filler.enabled = true
	result.text = "Measuring beams with 12 surrounding lights…"
	crowded_delta = await measure_pair()
	report = "%s\nBrightness gain (plain / PCF5): isolated %.4f / %.4f; crowded %.4f / %.4f\nFPS: %d · Both lamps ON. Positive gains mean pixels brightened.\nIsolated GPU comparison only; the village bug is not yet confirmed fixed." % [device,isolated_delta.x,isolated_delta.y,crowded_delta.x,crowded_delta.y,Engine.get_frames_per_second()]
	result.text = report.trim_prefix(device + "\n")
	print(report)
	run_button.disabled = false
	running = false
