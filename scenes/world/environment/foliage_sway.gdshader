shader_type canvas_item;
uniform float amount = 1.4;
void vertex() {
	// Move only drawn canopy pixels; roots, collision and sorting remain fixed.
	VERTEX.x += sin(TIME * 0.9 + MODEL_MATRIX[3].x * 0.02) * amount * pow(1.0 - UV.y, 2.0);
}
