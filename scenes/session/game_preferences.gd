class_name GamePreferences
extends RefCounted
const PATH := "user://settings.cfg"
static func load_values(path := PATH, effects_path := "user://environment.cfg") -> Dictionary:
	var config := ConfigFile.new()
	config.load(path)
	var effects := ConfigFile.new()
	effects.load(effects_path)
	return {"master":clampf(float(config.get_value("audio","master",0.8)),0,1),
		"music":clampf(float(config.get_value("audio","music",0.7)),0,1),
		"fullscreen":bool(config.get_value("display","fullscreen",true)),
		"graphics":clampi(int(config.get_value("display","graphics",1 if OS.has_feature("mobile") else 2)),0,2),
		"gentle":bool(effects.get_value("effects","reduced",OS.has_feature("mobile")))}
static func apply(values: Dictionary, persist := true, path := PATH, effects_path := "user://environment.cfg") -> Error:
	GraphicsProfile.selected = clampi(int(values.get("graphics",1 if OS.has_feature("mobile") else 2)),0,2)
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,"Music")
	for pair in [["Master","master"],["Music","music"]]:
		var index := AudioServer.get_bus_index(pair[0])
		var volume := clampf(float(values[pair[1]]),0,1)
		AudioServer.set_bus_mute(index,volume <= 0.001)
		AudioServer.set_bus_volume_db(index,linear_to_db(maxf(volume,0.001)))
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if not persist: return OK
	var config := ConfigFile.new()
	config.set_value("audio","master",values.master)
	config.set_value("audio","music",values.music)
	config.set_value("display","fullscreen",values.fullscreen)
	config.set_value("display","graphics",GraphicsProfile.selected)
	var result := config.save(path)
	var effects := ConfigFile.new()
	effects.load(effects_path)
	effects.set_value("effects","reduced",values.gentle)
	var effects_result := effects.save(effects_path)
	return result if result != OK else effects_result
