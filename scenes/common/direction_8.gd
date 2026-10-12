class_name Direction8
extends RefCounted

## 8-way directional mathematics and naming utilities for Project Kaidto.
##
## Shared between Player, NPC wanderers, Barangay Tanod patrol AI, and traditional
## minigame characters (e.g. Tumbang Preso, Agawan Base). Standardizes octant angles,
## diagonal classification, and sprite sheet animation naming conventions.

## 8 discrete compass directions matching isometric top-down perspective.
enum FacingDirection {
	EAST,
	SOUTH_EAST,
	SOUTH,
	SOUTH_WEST,
	WEST,
	NORTH_WEST,
	NORTH,
	NORTH_EAST,
}

## Radian angles corresponding to each FacingDirection enum value (EAST = 0.0).
const DIRECTION_ANGLES: Array[float] = [
	0.0,           # EAST
	PI * 0.25,     # SOUTH_EAST
	PI * 0.5,      # SOUTH
	PI * 0.75,     # SOUTH_WEST
	PI,            # WEST
	-PI * 0.75,    # NORTH_WEST
	-PI * 0.5,     # NORTH
	-PI * 0.25,    # NORTH_EAST
]


## Converts a 2D vector into the closest 8-way FacingDirection.
##
## Divides the unit circle into 8 equal 45-degree sectors with round-to-nearest.
static func from_vector(vector: Vector2) -> FacingDirection:
	if vector == Vector2.ZERO:
		return FacingDirection.SOUTH_EAST
	var angle := vector.angle()
	var octant := posmod(int(round(angle / (PI / 4.0))), 8)
	if octant >= 0 and octant < 8:
		return octant as FacingDirection
	return FacingDirection.SOUTH_EAST


## Returns the angle in radians for a given 8-way FacingDirection.
static func to_angle(direction: FacingDirection) -> float:
	if direction >= 0 and direction < DIRECTION_ANGLES.size():
		return DIRECTION_ANGLES[direction]
	return 0.0


## Returns the normalized 2D direction vector for a given 8-way FacingDirection.
static func to_vector(direction: FacingDirection) -> Vector2:
	return Vector2.from_angle(to_angle(direction))


## Returns true if the direction is diagonal (NE, SE, SW, NW).
static func is_diagonal(direction: FacingDirection) -> bool:
	return direction == FacingDirection.SOUTH_EAST \
		or direction == FacingDirection.SOUTH_WEST \
		or direction == FacingDirection.NORTH_WEST \
		or direction == FacingDirection.NORTH_EAST


## Returns the primary sprite animation prefix matching Project Kaidto spritesheets.
static func get_direction_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.EAST:
			return "east"
		FacingDirection.SOUTH_EAST:
			return "east_south"
		FacingDirection.SOUTH:
			return "south"
		FacingDirection.SOUTH_WEST:
			return "west_south"
		FacingDirection.WEST:
			return "west"
		FacingDirection.NORTH_WEST:
			return "west_north"
		FacingDirection.NORTH:
			return "north"
		FacingDirection.NORTH_EAST:
			return "east_north"
		_:
			return "south"


## Returns alternative naming convention prefix (e.g. south_east vs east_south).
static func get_alternate_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.SOUTH_EAST:
			return "south_east"
		FacingDirection.SOUTH_WEST:
			return "south_west"
		FacingDirection.NORTH_WEST:
			return "north_west"
		FacingDirection.NORTH_EAST:
			return "north_east"
		_:
			return ""


## Returns the dominant cardinal fallback prefix if a diagonal sprite animation is missing.
static func get_cardinal_fallback_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.EAST:
			return "east"
		FacingDirection.SOUTH_EAST, FacingDirection.SOUTH, FacingDirection.SOUTH_WEST:
			return "south"
		FacingDirection.WEST:
			return "west"
		FacingDirection.NORTH_WEST, FacingDirection.NORTH, FacingDirection.NORTH_EAST:
			return "north"
		_:
			return "south"
