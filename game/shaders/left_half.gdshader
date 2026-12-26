shader_type canvas_item;
// A full-screen picture that is only there on the left, and fades out in the middle.

void fragment() {
	COLOR.a *= 1.0 - clamp((SCREEN_UV.x - 0.42) / 0.16, 0.0, 1.0);
}
