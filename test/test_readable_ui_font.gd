extends SceneTree

## Checks effective fonts and text fitting in the actual 1080x720 UI scenes.
const FONT_PATH := "res://assets/fonts/PatrickHand-Regular.ttf"
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	root.size = Vector2i(1080, 720)
	var map := load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate() as Node2D
	root.add_child(map)
	var cycle: DayNightCycle = map.get_node("DayNightCycle")
	cycle.is_paused = true
	var hud: DayNightHUD = map.get_node("DayNightHUD")
	hud.show_notification("Maliwanag ang Buwan!", "Puwede nang mag-Taguan! Pumili ng Base Tree sa malalaking puno.", 30.0)
	var coordinator: TaguanMatchCoordinator = map.get_node("TaguanMatchCoordinator")
	coordinator.hud.set_hud_visible(true)
	coordinator.hud.update_chant("Tagu-taguan, maliwanag ang buwan!")
	coordinator.hud.update_status("Nakatago: 3\nLigtas: 0\nTaya: Kaidto")
	var interactor: PlaymateInteractor = map.get_node("Playmates/Junjun/PlaymateInteractor")
	_check(not interactor.dialogue_badge.visible, "Idle playmates have no dialogue label")
	_check(not map.get_node("Playmates/Junjun/Nametag").visible, "Idle playmates have no visible nametag")
	interactor.show_dialogue("Tara, Taguan tayo! Maghanap ka ng Base Tree!", 30.0)
	await process_frame
	await process_frame
	var labels := map.find_children("*", "Label", true, false)
	_check(labels.size() > 20, "Must exercise HUD, dialogue, and minigame text")
	for label: Label in labels:
		var font := label.label_settings.font if label.label_settings != null and label.label_settings.font != null else label.get_theme_font("font")
		_check(font.resource_path == FONT_PATH, "%s uses a different font" % label.get_path())
	_check((load(FONT_PATH) as Font).has_char(0x00f1), "Font must support Spanish/Filipino ñ")
	print("[PASS] All scene labels inherit the licensed handwritten font")
	var subtitle := hud.get_node("%NotificationSubtitle") as Label
	var title := hud.get_node("%NotificationTitle") as Label
	var content := subtitle.get_parent() as Control
	_check(subtitle.get_line_count() >= 2, "Long notification must wrap")
	_check(subtitle.size.x <= content.size.x + 0.1, "Notification text must stay within its signboard")
	_check(title.size.y + subtitle.size.y + 4 <= 228.1, "Notification text must fit the signboard's content height")
	for node_name in ["ChantLabel", "TimerLabel", "StatusLabel"]:
		var label: Label = coordinator.hud.find_child(node_name, true, false)
		_check(label.get_minimum_size().x <= 316, "Taguan text must fit its banner")
	print("[PASS] Notification wraps inside its frame and Taguan banner text fits")
	var dialogue: Label = interactor.dialogue_badge
	_check(dialogue.get_line_count() >= 2, "Speech supports multiple lines")
	_check(dialogue.visible and dialogue.text.begins_with("Jun-jun:\n"), "Speaker name appears in active dialogue")
	_check(dialogue.get_global_rect().end.y <= interactor.global_position.y - 105.0, "Dialogue stays above the sprite")
	interactor.clear_dialogue()
	_check(not dialogue.visible, "Closing dialogue also hides the speaker name")
	print("[PASS] Names are visible only with dialogue")
	map.free()
	if failures == 0: print("ALL READABLE UI FONT TESTS PASSED")
	quit(1 if failures else 0)
