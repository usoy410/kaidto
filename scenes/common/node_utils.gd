class_name NodeUtils
extends RefCounted

## Utility helper providing resilient scene tree node discovery for Project Kaidto.
##
## Centralizes node lookups across groups, parents, and scene roots so UI components,
## controllers, and gameplay triggers do not replicate brittle search loops.

## Finds the active Player instance in the scene tree.
##
## Traverses groups first (fast O(1) group lookup), then checks current scene,
## and finally ascends the parent hierarchy if called from isolated sub-trees.
static func find_player(context: Node) -> Player:
	if context == null:
		return null

	if context.is_inside_tree() and context.get_tree() != null:
		var tree := context.get_tree()
		var found = tree.get_first_node_in_group("player")
		if found is Player:
			return found as Player

		if tree.current_scene != null:
			var sc_found = tree.current_scene.find_child("Player", true, false)
			if sc_found is Player:
				return sc_found as Player

	# Search up parent hierarchy for orphaned or pre-tree instances
	var curr: Node = context.get_parent()
	while curr != null:
		if curr is Player:
			return curr as Player
		if curr.has_node("Player"):
			var p = curr.get_node("Player")
			if p is Player:
				return p as Player
		for child in curr.get_children():
			if child is Player:
				return child as Player
		curr = curr.get_parent()

	return null


## Finds the active DayNightCycle instance in the scene tree.
##
## Checks tree group first, then checks scene root and immediate siblings.
static func find_day_night_cycle(context: Node) -> DayNightCycle:
	if context == null:
		return null

	if context.is_inside_tree() and context.get_tree() != null:
		var tree := context.get_tree()
		var group_node = tree.get_first_node_in_group("day_night_cycle")
		if group_node is DayNightCycle:
			return group_node as DayNightCycle

		if tree.current_scene != null:
			var sc_found = tree.current_scene.find_child("DayNightCycle", true, false)
			if sc_found is DayNightCycle:
				return sc_found as DayNightCycle

	var curr: Node = context.get_parent()
	while curr != null:
		if curr is DayNightCycle:
			return curr as DayNightCycle
		if curr.has_node("DayNightCycle"):
			var dnc = curr.get_node("DayNightCycle")
			if dnc is DayNightCycle:
				return dnc as DayNightCycle
		for child in curr.get_children():
			if child is DayNightCycle:
				return child as DayNightCycle
		curr = curr.get_parent()

	return null


## Finds the active TaguanMatchCoordinator instance in the scene tree or hierarchy.
static func find_taguan_coordinator(context: Node) -> Node:
	if context == null:
		return null

	if context.is_inside_tree() and context.get_tree() != null:
		var tree := context.get_tree()
		var group_node = tree.get_first_node_in_group("taguan_coordinators")
		if group_node != null:
			return group_node
		if tree.root != null:
			var r_found = tree.root.find_child("TaguanMatchCoordinator", true, false)
			if r_found != null:
				return r_found

	var curr: Node = context.get_parent()
	while curr != null:
		if "TaguanMatchCoordinator" in curr.name:
			return curr
		if curr.has_node("TaguanMatchCoordinator"):
			return curr.get_node("TaguanMatchCoordinator")
		for child in curr.get_children():
			if "TaguanMatchCoordinator" in child.name:
				return child
		curr = curr.get_parent()

	return null
