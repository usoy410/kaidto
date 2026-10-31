shader_type canvas_item;
uniform bool gentle = false;
float grain(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec4 base = COLOR;
	float pencil = grain(floor(UV * vec2(1600.0, 160.0)));
	float ripple = sin(UV.x * 100.0 + UV.y * 25.0 + (gentle ? 0.0 : TIME * 0.4));
	COLOR = vec4(base.rgb * (0.89 + pencil * 0.18) + vec3(0.035) * smoothstep(0.95, 1.0, ripple), base.a);
}
