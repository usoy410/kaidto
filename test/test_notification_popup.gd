extends SceneTree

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
	assert(clipper != null, "NotificationClipper node should exist in HUD")
	assert(clipper.clip_contents == true, "NotificationClipper must have clip_contents enabled")
	
	var popup: Control = hud.get_node_or_null("%NotificationPopup")
	assert(popup != null, "NotificationPopup node should exist in HUD")
	
	var title_lbl: Label = hud.get_node_or_null("%NotificationTitle")
	assert(title_lbl != null, "NotificationTitle label should exist in HUD")
	
	var subtitle_lbl: Label = hud.get_node_or_null("%NotificationSubtitle")
	assert(subtitle_lbl != null, "NotificationSubtitle label should exist in HUD")
	
	# Initial state verification
	assert(clipper.visible == false, "NotificationClipper should initially be invisible")
	assert(is_equal_approx(popup.position.y, DayNightHUD.POPUP_RETRACTED_Y), "NotificationPopup should initially be at POPUP_RETRACTED_Y")
	print("[PASS] Initial hidden state verified (invisible clipper, retracted position y=%f)" % DayNightHUD.POPUP_RETRACTED_Y)
	
	# Test show_notification
	hud.show_notification("Curfew Alert")
	assert(clipper.visible == true, "NotificationClipper should be visible when notification shown")
	assert(title_lbl.text == "Curfew Alert", "Notification title should be 'Curfew Alert'")
	assert(subtitle_lbl.visible == false, "Subtitle should be hidden when empty")
	print("[PASS] show_notification('Curfew Alert') successfully set title and visibility")
	
	# Test curfew_started signal handler
	hud._on_curfew_started()
	assert(title_lbl.text == "Curfew Alert", "Curfew start must set notification title to 'Curfew Alert'")
	print("[PASS] _on_curfew_started displays 'Curfew Alert'")
	
	# Test curfew_ended signal handler
	hud._on_curfew_ended()
	assert(title_lbl.text == "Curfew Lifted", "Curfew end must set notification title to 'Curfew Lifted'")
	print("[PASS] _on_curfew_ended displays 'Curfew Lifted'")
	
	# Test backward compatibility accessors
	assert(hud.curfew_banner != null, "Compatibility curfew_banner accessor should not be null")
	assert(hud.curfew_title != null, "Compatibility curfew_title accessor should not be null")
	assert(hud.curfew_subtitle != null, "Compatibility curfew_subtitle accessor should not be null")
	print("[PASS] Backward compatibility accessors verified")
	
	print("\nALL NOTIFICATION POPUP TESTS PASSED SUCCESSFULLY!")
	quit(0)
