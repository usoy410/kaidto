extends SceneTree

func _init(): call_deferred("run")

func press(key: Key):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	var coord = map.get_node("TaguanMatchCoordinator")
	coord.set_physics_process(false)
	map.get_node("DayNightCycle").is_paused = true
	map.get_node("DayNightCycle").set_time(21.0)
	var base = map.get_node("Props/TaguanBaseSpot1")
	var player = map.get_node("Player")
	var kids = map.get_node("Playmates").get_children()
	var participants: Array[Node2D] = [player]
	for kid in kids:
		participants.append(kid)
		kid.set_physics_process(false)
		kid.wander_controller.set_physics_process(false)
	for limit in [3, 5]:
		var party := map.get_node("PartyCompanions") as PartyCompanions
		for kid in kids: party.invite(kid)
		coord.active_base = base
		coord.invited_playmates.assign(kids)
		coord._trigger_game_start_from_base(player)
		assert(coord.phase == coord.MatchPhase.SETUP)
		assert(coord.series_panel.visible and not player.is_physics_processing())
		press(KEY_5 if limit == 5 else KEY_3)
		press(KEY_ENTER)
		assert(coord.series.round_limit == limit and coord.phase == coord.MatchPhase.MAIBA_TAYA)
		# Deterministically select the first seeker after checking setup -> Maiba.
		coord.start_match(base, kids[0], participants)
		assert(player.is_physics_processing())
		for index in range(1, limit + 1):
			assert(coord.series.round_number == index and coord.phase == coord.MatchPhase.COUNTING)
			coord.phase = coord.MatchPhase.SEEKING
			var old_seeker = coord.taya
			var first = coord.hiders[0]
			coord.spotted_hiders.append(coord.hiders[-1])
			assert(coord.series.first_caught == null, "Spotting alone must never choose next seeker")
			if index != 2:
				coord.roster.catch_hider(first, base.global_position)
				assert(coord.series.first_caught == first)
			# Saving the last hider triggers Save All in caught rounds.
			for hider in coord.hiders.duplicate():
				if not coord.caught_hiders.has(hider): coord.roster.save_hider(hider, base.global_position)
			coord._check_round_end_condition()
			assert(coord.phase == coord.MatchPhase.ROUND_OVER)
			assert(coord.series.results.size() == index)
			assert(coord.series.next_seeker == (old_seeker if index == 2 else first))
			assert(coord.series_panel.visible and not player.is_physics_processing())
			coord._conclude_round()
			assert(coord.series.results.size() == index, "Duplicate result signals cannot append twice")
			if index < limit:
				var next = coord.series.next_seeker
				press(KEY_ENTER)
				assert(coord.taya == next and coord.phase == coord.MatchPhase.COUNTING)
				assert(coord.caught_hiders.is_empty() and coord.saved_hiders.is_empty())
				assert(coord.series.first_caught == null)
				assert(player.is_physics_processing())
		assert(coord.series_panel.mode == "final")
		coord.advance_round()
		assert(coord.series.round_number == limit, "No extra round after match end")
		if limit == 3:
			press(KEY_ENTER)
			assert(coord.phase == coord.MatchPhase.SETUP and coord.series.results.is_empty())
			assert(party.members().size() == kids.size(), "Replay keeps the same playmates")
			coord.confirm_series_setup(3)
			assert(coord.phase == coord.MatchPhase.MAIBA_TAYA, "Replay chooses a fresh first seeker")
			coord.cancel_match()
		else:
			press(KEY_ESCAPE)
		assert(party.members().is_empty(), "Ending Taguan disbands the party")
		assert(coord.phase == coord.MatchPhase.IDLE and not coord.series_panel.visible)
		assert(player.is_physics_processing() and coord.series.round_number == 0)
	# Save All specifically clears caught roster, but must preserve first-catch succession.
	var series = TaguanSeries.new()
	series.begin(participants)
	coord.roster.setup(kids[0], participants)
	series.record_catch(player)
	for hider in coord.roster.hiders:
		if hider != kids[1]: coord.roster.catch_hider(hider, base.global_position)
	var rescue = coord.roster.save_hider(kids[1], base.global_position)
	assert(rescue.is_save_all and coord.roster.caught_hiders.is_empty())
	series.finish(kids[0], coord.roster.saved_hiders.size(), 0)
	assert(series.next_seeker == player, "Save All does not erase the first actual capture")
	# Curfew return closes results, clears history and releases the movement lock.
	coord.series.begin(participants)
	coord.phase = coord.MatchPhase.ROUND_OVER
	coord._set_menu_lock(true)
	map.get_node("CurfewOuting")._finish_outing(true)
	assert(coord.phase == coord.MatchPhase.IDLE and coord.series.results.is_empty())
	assert(not coord.series_panel.visible and player.is_physics_processing())
	coord.advance_round()
	coord.confirm_series_setup(5)
	assert(coord.phase == coord.MatchPhase.IDLE, "Stale menu actions cannot restart an outing")
	map.free()
	print("ALL TAGUAN SERIES TESTS PASSED")
	quit()
