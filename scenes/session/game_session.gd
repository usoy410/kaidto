extends Node

signal launch_failed(message: String)
const WORLD := "res://scenes/session/rendering/world_presentation.tscn"
const MENU := "res://scenes/ui/main_menu/main_menu.tscn"
var save_path := "user://barrio_checkpoint.cfg"
var world: Node
var round_checkpoint := {}
var busy := false
var autosave := 0.0
var pause_layer: CanvasLayer
var pause_panel: Control
var status: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	GamePreferences.apply(GamePreferences.load_values(),false)

func has_save() -> bool: return not WorldCheckpoint.read(save_path).is_empty()

func enter_world(resume: bool) -> void:
	if busy: return
	var data := WorldCheckpoint.read(save_path) if resume else {}
	if resume and data.is_empty():
		launch_failed.emit("No valid save was found.")
		return
	busy = true
	var compatibility := get_node("/root/LightCompatibility")
	if compatibility.running: await compatibility.finished
	get_window().content_scale_size = Vector2i(1080,720)
	get_tree().paused = false
	var result := get_tree().change_scene_to_file(WORLD)
	if result != OK:
		busy = false
		launch_failed.emit("Could not open the barrio. Please try again.")
		return
	await get_tree().scene_changed
	await get_tree().physics_frame
	world = get_tree().current_scene.world
	round_checkpoint.clear()
	var coord: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
	coord.match_started.connect(func(_base,_taya):
		round_checkpoint = WorldCheckpoint.capture(world)
		save_now())
	coord.match_concluded.connect(func(_saved,_caught):
		round_checkpoint.clear()
		save_now())
	coord.match_cancelled.connect(func():
		round_checkpoint.clear()
		call_deferred("save_now"))
	if resume and not WorldCheckpoint.restore(world,data):
		launch_failed.emit("The saved round could not be restored. Returned to the barrio.")
	_build_pause_menu()
	busy = false
	save_now()

func save_now() -> Error:
	if not is_instance_valid(world): return ERR_UNAVAILABLE
	var coord: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
	var data := round_checkpoint if coord.phase in [coord.MatchPhase.COUNTING,coord.MatchPhase.SEEKING] and not round_checkpoint.is_empty() else WorldCheckpoint.capture(world)
	return WorldCheckpoint.write(save_path,data)

func _process(delta: float) -> void:
	if not is_instance_valid(world) or get_tree().paused or busy: return
	autosave += delta
	if autosave >= 30.0:
		autosave = 0.0
		save_now()

func _build_pause_menu() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 100
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(pause_layer)
	var menu_button := CrayonHUDButton.create(preload("res://assets/ui/crayon/pause_icon_v002.png"),64,"Esc")
	menu_button.name = "PauseButton"
	menu_button.tooltip_text = "Pause / Resume (Esc)"
	menu_button.pressed.connect(toggle_pause)
	pause_layer.add_child(menu_button)
	menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_button.offset_left = -88
	menu_button.offset_right = -24
	menu_button.offset_top = 18
	menu_button.offset_bottom = 82
	var shade := ColorRect.new()
	shade.color = Color(0.12,0.08,0.04,0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_layer.add_child(shade)
	pause_panel = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",MenuStyle.panel())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	panel.add_child(column)
	column.add_child(MenuStyle.label("Sandali muna",36))
	status = MenuStyle.label("Continue reloads unfinished rounds from counting.\nCompleted rounds are kept.",18)
	column.add_child(status)
	var resume_button := MenuStyle.button("Resume",true)
	resume_button.pressed.connect(toggle_pause)
	column.add_child(resume_button)
	var back := MenuStyle.button("Save & Main Menu")
	back.pressed.connect(return_to_menu)
	column.add_child(back)
	pause_panel.hide()

func toggle_pause() -> void:
	if not is_instance_valid(pause_panel): return
	get_tree().paused = not get_tree().paused
	pause_panel.visible = get_tree().paused
	if pause_panel.visible: pause_panel.find_children("*","Button",true,false)[0].grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(world) and event.is_action_pressed("ui_cancel"):
		toggle_pause()
		get_viewport().set_input_as_handled()

func return_to_menu() -> void:
	if save_now() != OK:
		status.text = "Could not save. Stay here and try again."
		return
	get_tree().paused = false
	world = null
	round_checkpoint.clear()
	get_tree().change_scene_to_file(MENU)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if is_instance_valid(world) and save_now() != OK:
			if not get_tree().paused: toggle_pause()
			status.text = "Could not save. Please try Save & Main Menu again."
			return
		get_tree().quit()
