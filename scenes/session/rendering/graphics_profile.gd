class_name GraphicsProfile
extends RefCounted

const NAMES := ["Performance", "Balanced", "Quality"]
const SCALES := [0.60, 0.75, 1.0]
static var adaptive_active := false
static var selected := 1 if OS.has_feature("mobile") else 2

static func scale_factor() -> float: return SCALES[selected]
static func shadow_limit() -> int: return [1,2,4][selected]
static func activity_interval() -> float: return [0.25,0.15,0.1][selected]

## Camera-relative visibility with a generous margin avoids wake-up pop-in.
static func near_camera(actor: Node2D, margin := 160.0) -> bool:
	if not actor.is_inside_tree(): return true
	var viewport := actor.get_viewport()
	if viewport.get_camera_2d() == null: return true
	return viewport.get_visible_rect().grow(margin).has_point(actor.get_global_transform_with_canvas().origin)

static func animate(actor: Node2D) -> bool:
	return not adaptive_active or near_camera(actor)
