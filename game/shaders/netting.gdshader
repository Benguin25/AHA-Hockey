shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

// Woven cord with knots. UV is in metres along and down the netting, so the
// cords bend with it. Fades to an even haze when far away.
const float CORDS = 17.0;

void fragment() {
	vec2 g = UV * CORDS;
	vec2 w = fwidth(g);
	vec2 d = 0.5 - abs(fract(g) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(0.055), vec2(0.055) + w * 1.2 + 0.02, d);
	float knot = 1.0 - smoothstep(0.10, 0.15 + max(w.x, w.y), length(d));
	float sharp = max(max(l.x, l.y), knot);
	float seen = mix(sharp, 0.26, clamp(max(w.x, w.y) * 1.6 - 0.2, 0.0, 1.0));
	// Seen edge on, the cords crowd together.
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = vec3(0.93, 0.94, 0.95);
	EMISSION = vec3(0.16);
	ROUGHNESS = 0.9;
	ALPHA = clamp(seen * (0.82 + 0.3 * edge * edge), 0.0, 0.95);
}
