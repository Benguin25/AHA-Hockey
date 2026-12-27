shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The streak behind a fast puck. UV.x = across it, 0 to 1. UV.y = how hot this
// part is: 0 for a pass, 1 for the hardest slap shot. COLOR.a = how solid.

void fragment() {
	float off = abs(UV.x - 0.5) * 2.0;
	float hot = UV.y;
	float soft = 1.0 - smoothstep(0.25, 1.0, off);
	float core = (1.0 - smoothstep(0.0, 0.40, off)) * hot;
	// Deep colours: the ice is nearly white, and anything pale is lost on it.
	vec3 flame = mix(vec3(1.0, 0.24, 0.015), vec3(0.95, 0.055, 0.004), hot);
	ALBEDO = mix(flame, vec3(1.0, 0.42, 0.02), core);
	ALPHA = COLOR.a * soft;
}
