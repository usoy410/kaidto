class_name WorldCheckpoint
extends RefCounted
const VERSION := 1
const MINIGAME_POINTS := {
	"agawan_gmrc": ["AgawanRecruitment", ["cooperation", "respect"]],
	"tumbang_gmrc": ["TumbangRecruitment", ["honesty", "fair_play", "sportsmanship"]],
}
static func capture(world: Node) -> Dictionary:
	var player: Player = world.get_node("Player")
	var clock: DayNightCycle = world.get_node("DayNightCycle")
	var coord: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
	var data := {"version":VERSION,"day":clock.current_day,"hour":clock.current_hour,
		"position":player.position,"flashlight":player.is_flashlight_on(),"match":{}}
	var party := world.get_node_or_null("PartyCompanions") as PartyCompanions
	if party != null:
		var paths: Array[String] = []
		for member in party.members():
			paths.append(str(world.get_path_to(member)))
		data.party = paths
	for field in MINIGAME_POINTS:
		var recruitment := world.get_node_or_null(MINIGAME_POINTS[field][0])
		if recruitment != null: data[field] = recruitment.totals.duplicate()
	if coord.phase in [coord.MatchPhase.COUNTING,coord.MatchPhase.SEEKING,coord.MatchPhase.ROUND_OVER]:
		var participants: Array[String] = []
		for actor in coord.series.participants: participants.append(str(world.get_path_to(actor)))
		data.match = {"participants":participants,"base":str(world.get_path_to(coord.active_base)),
			"seeker":str(world.get_path_to(coord.taya)),"round":coord.series.round_number,
			"limit":coord.series.round_limit,"results":coord.series.results.duplicate(true),
			"over":coord.phase == coord.MatchPhase.ROUND_OVER,
			"next":str(world.get_path_to(coord.series.next_seeker)) if is_instance_valid(coord.series.next_seeker) else "",
			"first":str(world.get_path_to(coord.series.first_caught)) if is_instance_valid(coord.series.first_caught) else ""}
	return data
static func valid(data: Dictionary) -> bool:
	if not (data.get("version") == VERSION and data.get("position") is Vector2 and data.get("day") is int and data.day >= 1 and data.get("hour") is float and is_finite(data.hour) and data.hour >= 0 and data.hour < 24 and data.position.is_finite() and data.position.length() < 3000 and data.get("match") is Dictionary): return false
	for field in MINIGAME_POINTS:
		if not data.has(field): continue
		var gmrc = data[field]
		if not gmrc is Dictionary: return false
		for key in MINIGAME_POINTS[field][1]:
			if not gmrc.get(key) is int or gmrc[key] < 0: return false
	var party_paths = data.get("party", [])
	if not party_paths is Array or party_paths.size() >= PartyCompanions.MAX_PLAYERS: return false
	for path in party_paths:
		if not path is String or path.is_empty(): return false
	var state: Dictionary = data.match
	if state.is_empty(): return true
	if not (state.get("participants") is Array and state.participants.size() >= 3 and state.participants.size() <= 5 and state.get("results") is Array and state.results.size() <= 5): return false
	for key in ["base","seeker","next","first"]:
		if not state.get(key) is String: return false
	if not (state.get("limit") in [3,5] and state.get("round") is int and state.round >= 1 and state.round <= state.limit and state.get("over") is bool): return false
	for path in state.participants:
		if not path is String or path.is_empty(): return false
	for result in state.results:
		if not result is Dictionary: return false
		for key in ["round","saved","caught"]:
			if not result.get(key) is int: return false
		for key in ["seeker","next"]:
			if not result.get(key) is String: return false
	return true
static func write(path: String, data: Dictionary) -> Error:
	if not valid(data): return ERR_INVALID_DATA
	var config := ConfigFile.new()
	config.set_value("checkpoint","data",data)
	var result := config.save(path + ".tmp")
	if result != OK: return result
	return DirAccess.rename_absolute(path + ".tmp",path)
static func read(path: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK: return {}
	var data = config.get_value("checkpoint","data",{})
	return data if data is Dictionary and valid(data) else {}
static func restore(world: Node, data: Dictionary) -> bool:
	if not valid(data): return false
	var player: Player = world.get_node("Player")
	var clock: DayNightCycle = world.get_node("DayNightCycle")
	clock.current_day = data.day
	clock.set_time(data.hour)
	var space := player.get_world_2d().direct_space_state
	if not PlaymatePathPlanner.find_path(player.position,data.position,space).is_empty(): player.position = data.position
	player.set_flashlight_on(bool(data.get("flashlight",false)))
	player.get_node("Camera2D").reset_smoothing()
	for field in MINIGAME_POINTS:
		var recruitment := world.get_node_or_null(MINIGAME_POINTS[field][0])
		if recruitment != null and data.has(field):
			for key in MINIGAME_POINTS[field][1]:
				recruitment.totals[key] = data[field][key]
	var party := world.get_node_or_null("PartyCompanions") as PartyCompanions
	if party != null:
		for path in data.get("party", []):
			var member := world.get_node_or_null(NodePath(path)) as Node2D
			if member != null and world.is_ancestor_of(member):
				party.invite(member)
	var match_data: Dictionary = data.match
	if match_data.is_empty(): return true
	var coord: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
	var participants: Array[Node2D] = []
	for path in match_data.get("participants",[]):
		var actor := world.get_node_or_null(NodePath(path))
		if actor is Player or actor is Playmate: participants.append(actor)
	var base := world.get_node_or_null(NodePath(match_data.get("base",""))) as Area2D
	var seeker := world.get_node_or_null(NodePath(match_data.get("seeker",""))) as Node2D
	if participants.size() < 3 or not participants.has(seeker) or base == null or not base.is_in_group("taguan_base_spots"): return false
	coord.series.begin(participants,int(match_data.get("limit",3)))
	coord.series.round_number = clampi(int(match_data.get("round",1)),1,coord.series.round_limit)
	for result in match_data.get("results",[]):
		if result is Dictionary: coord.series.results.append(result)
	for actor in participants:
		if actor is Playmate: actor.is_invited = true
	if not bool(match_data.get("over",false)):
		coord.start_match(base,seeker,participants)
	else:
		coord.active_base = base
		coord.roster.setup(seeker,participants)
		coord.phase = coord.MatchPhase.ROUND_OVER
		coord.series.next_seeker = world.get_node_or_null(NodePath(match_data.get("next",""))) as Node2D
		coord.series.first_caught = world.get_node_or_null(NodePath(match_data.first)) as Node2D if not str(match_data.get("first","")).is_empty() else null
		if not participants.has(coord.series.next_seeker): coord.series.next_seeker = seeker
		for actor in participants:
			if actor is Playmate:
				actor.stop_movement()
				actor.taguan_state = Playmate.TaguanState.SAVED
		coord._set_menu_lock(true)
		coord.series_panel.show_results(coord.series)
	return true
