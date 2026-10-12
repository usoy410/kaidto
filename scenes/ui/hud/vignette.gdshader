shader_type canvas_item;

// Vignette screen shader for Project Kaidto.
// Darkens peripheral view to completely blacken around a perimeter around the player.

uniform vec2 player_screen_pos = vec2(0.5, 0.5);
uniform float inner_radius : hint_range(0.0, 1.0) = 0.28;
uniform float outer_radius : hint_range(0.0, 1.5) = 0.48;
uniform vec4 vignette_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float vignette_opacity : hint_range(0.0, 1.0) = 1.0;
uniform float aspect_ratio = 1.5;

void fragment() {
	vec2 diff = UV - player_screen_pos;
	diff.x *= aspect_ratio;
	float dist = length(diff);
	float factor = smoothstep(inner_radius, outer_radius, dist);
	COLOR = vec4(vignette_color.rgb, factor * vignette_color.a * vignette_opacity);
}
