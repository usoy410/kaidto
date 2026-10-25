class_name SeekerConeDrawing
extends RefCounted

## Keeps cone and diagnostic drawing separate from target scanning.
static func draw(cone: Node2D) -> void:
	if cone.view_distance <= 0.0:
		return

	var half_fov := deg_to_rad(cone.fov_angle_deg * 0.5)
	var start_angle: float = cone.facing_angle - half_fov
	var end_angle: float = cone.facing_angle + half_fov

	# 1. Draw 85-degree vision cone mesh
	if cone.show_visual_cone:
		var segments := 18
		var points := PackedVector2Array([Vector2.ZERO])
		for i in range(segments + 1):
			var t := float(i) / float(segments)
			var angle := lerp_angle(start_angle, end_angle, t)
			points.append(Vector2(cos(angle), sin(angle)) * cone.view_distance)

		if points.size() >= 3:
			cone.draw_colored_polygon(points, cone.cone_color)
			for i in range(1, points.size()):
				cone.draw_line(points[i - 1], points[i], cone.cone_outline_color, 1.0)
			cone.draw_line(points[points.size() - 1], Vector2.ZERO, cone.cone_outline_color, 1.0)

	# 2. Draw Line-of-Sight rays and stealth indicators (matching reference guide)
	if cone.show_debug_los:
		# Draw FOV boundary rays
		var left_tip: Vector2 = Vector2(cos(start_angle), sin(start_angle)) * cone.view_distance
		var right_tip: Vector2 = Vector2(cos(end_angle), sin(end_angle)) * cone.view_distance
		cone.draw_line(Vector2.ZERO, left_tip, Color(1.0, 1.0, 1.0, 0.4), 1.5)
		cone.draw_line(Vector2.ZERO, right_tip, Color(1.0, 1.0, 1.0, 0.4), 1.5)

		for ray in cone.debug_los_rays:
			var t_pos: Vector2 = cone.to_local(ray["target_pos"])
			var reason: String = ray["reason"]

			if reason == "visible":
				# Green Line-of-Sight ray
				cone.draw_line(Vector2.ZERO, t_pos, Color(0.2, 0.9, 0.3, 0.85), 2.0)
				cone.draw_circle(t_pos, 4.0, Color(0.2, 0.9, 0.3, 0.9))
			elif reason == "behind_wall":
				# Red line to wall collision point + 'X' mark
				var hit_p: Vector2 = cone.to_local(ray["hit_point"])
				cone.draw_line(Vector2.ZERO, hit_p, Color(0.95, 0.25, 0.25, 0.8), 1.5)
				cone.draw_line(hit_p + Vector2(-3, -3), hit_p + Vector2(3, 3), Color(1.0, 0.2, 0.2, 0.95), 2.0)
				cone.draw_line(hit_p + Vector2(3, -3), hit_p + Vector2(-3, 3), Color(1.0, 0.2, 0.2, 0.95), 2.0)
			elif reason == "stealth_hidden":
				# Red stealth circle ring around concealing bush
				cone.draw_line(Vector2.ZERO, t_pos, Color(1.0, 0.4, 0.4, 0.4), 1.0)
				cone.draw_arc(t_pos, 16.0, 0, TAU, 16, Color(0.95, 0.25, 0.25, 0.9), 1.8)
