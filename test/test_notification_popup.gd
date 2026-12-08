extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

## Automated test verifying the hanging wooden notification popup underneath the clock frame.
func _init() -> void:
	print("--- Running Notification Popup Verification ---")

	var hud_scene_res = load("res://scenes/ui/hud/day_night_hud.tscn")
	if hud_scene_res == null:
		push_error("FAILED: Unable to load day_night_hud.tscn")
		quit(1)
		return

	var hud: DayNightHUD = hud_scene_res.instantiate()
	root.add_child(hud)

	var clipper: Control = hud.get_node_or_null("%NotificationClipper")
	check(clipper != null, "NotificationClipper node should exist in HUD")

	var popup: Control = hud.get_node_or_null("%NotificationPopup")
	check(popup != null, "NotificationPopup node should exist in HUD")

	var title_lbl: Label = hud.get_node_or_null("%NotificationTitle")
	check(title_lbl != null, "NotificationTitle label should exist in HUD")

	var subtitle_lbl: Label = hud.get_node_or_null("%NotificationSubtitle")
	check(subtitle_lbl != null, "NotificationSubtitle label should exist in HUD")
	if failures > 0:
		hud.free()
		quit(1)
		return

	check(clipper.clip_contents, "NotificationClipper must have clip_contents enabled")
	# Initial state verification
	check(clipper.visible == false, "NotificationClipper should initially be invisible")
	check(is_equal_approx(popup.position.y, DayNightHUD.POPUP_RETRACTED_Y), "NotificationPopup should initially be at POPUP_RETRACTED_Y")
	print("[PASS] Initial hidden state verified (invisible clipper, retracted position y=%f)" % DayNightHUD.POPUP_RETRACTED_Y)

	# Test show_notification
	hud.show_notification("Curfew Alert")
	check(clipper.visible == true, "NotificationClipper should be visible when notification shown")
	check(title_lbl.text == "Curfew Alert", "Notification title should be 'Curfew Alert'")
	check(subtitle_lbl.visible == false, "Subtitle should be hidden when empty")
	print("[PASS] show_notification('Curfew Alert') successfully set title and visibility")

	# Test curfew_started signal handler
	hud._on_curfew_started()
	check(title_lbl.text == "Curfew na!", "Curfew start sets the localized title")
	check(subtitle_lbl.visible and subtitle_lbl.text.contains("Tanod"), "Curfew start explains that the Tanod is on patrol")

	# Test curfew_ended signal handler
	hud._on_curfew_ended()
	check(title_lbl.text == "Curfew Lifted", "Curfew end must set notification title to 'Curfew Lifted'")
	print("[PASS] _on_curfew_ended displays 'Curfew Lifted'")

	# Test backward compatibility accessors
	check(hud.curfew_banner != null, "Compatibility curfew_banner accessor should not be null")
	check(hud.curfew_title != null, "Compatibility curfew_title accessor should not be null")
	check(hud.curfew_subtitle != null, "Compatibility curfew_subtitle accessor should not be null")
	print("[PASS] Backward compatibility accessors verified")

	hud.free()
	if failures == 0: print("ALL NOTIFICATION POPUP TESTS PASSED")
	quit(int(failures > 0))
