class_name AtmosphereModulator
extends RefCounted

## Manages 24-hour Philippine atmospheric color keyframing and interpolation.
##
## Offloads ambient color mathematics and Gradient lookups from DayNightCycle (<150 lines).

## Calibrated 24-hour Philippine lighting palette.
## Ambient light colors designed to harmonize with warm halogen flashlight and street lanterns.
const TIME_KEYFRAMES: Array[Dictionary] = [
	{"hour": 0.0, "color": Color(0.07, 0.09, 0.20, 1.0)},
	{"hour": 4.5, "color": Color(0.08, 0.10, 0.22, 1.0)},
	{"hour": 5.5, "color": Color(0.52, 0.45, 0.62, 1.0)},
	{"hour": 6.5, "color": Color(0.88, 0.82, 0.72, 1.0)},
	{"hour": 8.0, "color": Color(0.96, 0.95, 0.92, 1.0)},
	{"hour": 12.0, "color": Color(1.00, 0.98, 0.95, 1.0)},
	{"hour": 13.0, "color": Color(1.00, 0.96, 0.90, 1.0)},
	{"hour": 14.0, "color": Color(1.00, 0.94, 0.84, 1.0)},
	{"hour": 16.5, "color": Color(1.00, 0.80, 0.58, 1.0)},
	{"hour": 17.5, "color": Color(0.98, 0.52, 0.25, 1.0)},
	{"hour": 18.0, "color": Color(0.48, 0.28, 0.52, 1.0)},
	{"hour": 19.0, "color": Color(0.20, 0.18, 0.36, 1.0)},
	{"hour": 20.5, "color": Color(0.08, 0.11, 0.23, 1.0)},
	{"hour": 24.0, "color": Color(0.07, 0.09, 0.20, 1.0)},
]

## Optional custom gradient for ambient sky color override.
var custom_gradient: Gradient


## Calculates the ambient color for a given hour (0.0 - 24.0), checking custom gradient first.
func get_ambient_color(hour: float) -> Color:
	if custom_gradient != null:
		return custom_gradient.sample(fmod(hour, 24.0) / 24.0)
	return get_color_for_hour(hour)


## Linearly interpolates atmospheric ambient color across calibrated time keyframes.
func get_color_for_hour(h: float) -> Color:
	var clamped_h: float = fmod(h, 24.0)
	if clamped_h < 0.0:
		clamped_h += 24.0
	for i in range(TIME_KEYFRAMES.size() - 1):
		var k1: Dictionary = TIME_KEYFRAMES[i]
		var k2: Dictionary = TIME_KEYFRAMES[i + 1]
		if clamped_h >= (k1.hour as float) and clamped_h <= (k2.hour as float):
			var span: float = (k2.hour as float) - (k1.hour as float)
			var t: float = (clamped_h - (k1.hour as float)) / span if span > 0.0 else 0.0
			return (k1.color as Color).lerp(k2.color as Color, t)
	return TIME_KEYFRAMES[0].color
