class_name MaibaTayaLogic
extends RefCounted

## Pure algorithmic referee for the traditional Filipino "Maiba Taya" selection.
##
## Choices:
##   0 = PALM_DOWN (Taob / Palm Face Down)
##   1 = PALM_UP (Tihaya / Palm Face Up)
##
## Rule:
##   The participants whose choice matches the minority (the unique one / ones)
##   remain in contention, while the majority are declared safe.
##   If there is an even tie (all same or equal split), the round is repeated.
##   If eliminating the majority would leave two finalists, the current candidates retry.
##   Contention continues until exactly 1 candidate remains — who becomes the Seeker (Taya).

const PALM_DOWN: int = 0
const PALM_UP: int = 1

## Resolves a single round of Maiba Taya.
## Returns a Dictionary with:
##   - is_resolved: bool (true if this round narrowed down or finalized candidates)
##   - is_tie: bool (true if all chose same or split equally)
##   - remaining: Array[Node2D] (candidates still in contention for Taya)
##   - safe: Array[Node2D] (participants who joined majority and became safe)
##   - seeker: Node2D (non-null if exactly 1 remained)
##   - ups: Array[Node2D]
##   - downs: Array[Node2D]
##   - status_message: String
static func resolve_round(candidates: Array[Node2D], choices: Dictionary) -> Dictionary:
	var result: Dictionary = {
		"is_resolved": false,
		"is_tie": false,
		"remaining": [],
		"safe": [],
		"seeker": null,
		"ups": [],
		"downs": [],
		"status_message": ""
	}

	if candidates.is_empty():
		return result

	if candidates.size() == 1:
		result.is_resolved = true
		result.remaining = candidates.duplicate()
		result.seeker = candidates[0]
		result.status_message = "%s ang Taya!" % [_get_name(candidates[0])]
		return result

	var ups: Array[Node2D] = []
	var downs: Array[Node2D] = []

	for c in candidates:
		var choice: int = choices.get(c, PALM_DOWN)
		if choice == PALM_UP:
			ups.append(c)
		else:
			downs.append(c)

	result.ups = ups
	result.downs = downs

	# Case 1: Everyone made the exact same choice (e.g. all up or all down)
	if ups.is_empty() or downs.is_empty():
		result.is_tie = true
		result.remaining = candidates.duplicate()
		result.status_message = "Pare-pareho lahat! Ulitin natin!"
		return result

	# Case 2: Equal number between up and down (e.g. 2 vs 2, or 1 vs 1 in 2-player)
	# User rule: 'but if they are equal number then they will all retry'
	if ups.size() == downs.size():
		result.is_tie = true
		result.remaining = candidates.duplicate()
		result.status_message = "Pantay ang bilang! Ulitin natin!"
		return result

	# Case 3: Uneven split (Minority vs Majority)
	var minority: Array[Node2D] = []
	var majority: Array[Node2D] = []

	if ups.size() < downs.size():
		minority = ups
		majority = downs
	else:
		minority = downs
		majority = ups

	# Two palm choices cannot produce a minority between two finalists.
	# Repeat with the current candidates; previously safe players stay out.
	if minority.size() == 2:
		result.is_tie = true
		result.remaining = candidates.duplicate()
		result.status_message = "Dalawa ang matitira! Ulit ang natitirang kalaro!"
		return result

	result.is_resolved = true
	result.remaining = minority
	result.safe = majority

	if minority.size() == 1:
		result.seeker = minority[0]
		result.status_message = "Naiba si %s! Siya ang Taya!" % [_get_name(minority[0])]
	else:
		result.status_message = "Naiwan ang naiba! Laban pa ang natitira!"

	return result


## Returns a clean display name for any character node.
static func _get_name(node: Node2D) -> String:
	if node == null:
		return "Kalaro"
	if node.is_in_group("player"):
		return "Kaidto"
	if node.get("playmate_name") != null:
		return str(node.get("playmate_name"))
	return node.name
