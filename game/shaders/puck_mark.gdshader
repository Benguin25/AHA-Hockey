shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, shadows_disabled;
// A soft halo round the puck, bright enough to find and faint enough to forget.
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float w = fwidth(r);
	float ring = 1.0 - smoothstep(0.035 - w, 0.035 + w, abs(r - 0.60));
	float glow = exp(-pow((r - 0.55) / 0.17, 2.0)) * 0.42;
	ALBEDO = vec3(1.0, 0.60, 0.16);
	ALPHA = max(ring * 0.70, glow) * smoothstep(1.0, 0.85, r);
}
