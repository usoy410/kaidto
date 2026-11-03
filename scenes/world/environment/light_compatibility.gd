class_name ShadowCompatibility
extends Node

## Probe only the Android GPU family with a confirmed shadowed-beam failure.
signal finished
const BEAM = preload("res://assets/sprites/characters/player/flashlight.png")
enum Mode { PCF5, HARD, UNSHADOWED }
static var mode := Mode.PCF5
var running := false
static var summary := "Shadows: PCF5 (default)"

func _ready() -> void:
	if needs_probe(OS.get_name(),RenderingServer.get_video_adapter_name(),OS.get_model_name()) and DisplayServer.get_name() != "headless":
		mode = Mode.UNSHADOWED
		running = true
		call_deferred("calibrate")

static func needs_probe(platform: String, adapter: String, model: String = "") -> bool:
	return platform == "Android" and (adapter.to_lower().replace(" ","").contains("mali-g52") or model.to_upper() == "TB330XU")

static func allows_shadows() -> bool:
	return mode != Mode.UNSHADOWED

static func apply(lamp: PointLight2D, requested: bool) -> void:
	lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF5 if mode == Mode.PCF5 else Light2D.SHADOW_FILTER_NONE
	lamp.shadow_enabled = requested and allows_shadows()

static func choose(plain: float, pcf: Vector2, hard: Vector2) -> Mode:
	# Require a working unblocked beam AND a dark sample behind the blocker.
	if plain > 0.03:
		if pcf.x > 0.03 and pcf.y < pcf.x * 0.3: return Mode.PCF5
		if hard.x > 0.03 and hard.y < hard.x * 0.3: return Mode.HARD
	return Mode.UNSHADOWED

func _sample(image: Image, x: int) -> float:
	var value := 0.0
	for y in range(80,90):
		for px in range(x,x+10):
			var c := image.get_pixel(px,y)
			value += (c.r+c.g+c.b)/3.0
	return value / 100.0

func calibrate() -> void:
	running = true
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960,180)
	viewport.world_2d = World2D.new()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var floor := Polygon2D.new()
	floor.color = Color(0.3,0.3,0.3)
	floor.polygon = PackedVector2Array([Vector2.ZERO,Vector2(960,0),Vector2(960,180),Vector2(0,180)])
	viewport.add_child(floor)
	var darkness := CanvasModulate.new()
	darkness.color = Color(0.2,0.2,0.2)
	viewport.add_child(darkness)
	var lamps: Array[PointLight2D] = []
	for i in 3:
		var lamp := PointLight2D.new()
		lamp.texture = BEAM
		lamp.offset = Vector2(138.5,9)
		lamp.position = Vector2(20+i*320,80)
		lamp.shadow_enabled = i != 0
		lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF5 if i == 1 else Light2D.SHADOW_FILTER_NONE
		lamp.enabled = false
		viewport.add_child(lamp)
		lamps.append(lamp)
		var blocker := LightOccluder2D.new()
		blocker.position = Vector2(180+i*320,50)
		blocker.occluder = OccluderPolygon2D.new()
		blocker.occluder.polygon = PackedVector2Array([Vector2.ZERO,Vector2(20,0),Vector2(20,60),Vector2(0,60)])
		viewport.add_child(blocker)
	for frame in 3: await RenderingServer.frame_post_draw
	var off := viewport.get_texture().get_image()
	for lamp in lamps: lamp.enabled = true
	for frame in 3: await RenderingServer.frame_post_draw
	var on := viewport.get_texture().get_image()
	var plain := _sample(on,130)-_sample(off,130)
	var pcf := Vector2(_sample(on,450)-_sample(off,450),_sample(on,560)-_sample(off,560))
	var hard := Vector2(_sample(on,770)-_sample(off,770),_sample(on,880)-_sample(off,880))
	mode = choose(plain,pcf,hard)
	summary = "Shadows: %s · plain %.4f · PCF5 %.4f/%.4f · hard %.4f/%.4f" % [Mode.keys()[mode],plain,pcf.x,pcf.y,hard.x,hard.y]
	print("Light compatibility: ",summary)
	viewport.queue_free()
	running = false
	finished.emit()
