shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec4 paper = texture(TEXTURE, UV);
	vec3 warm = mix(paper.rgb, vec3(1.0, 0.58, 0.19), 0.48);
	COLOR = vec4(warm, paper.a * COLOR.a);
}
