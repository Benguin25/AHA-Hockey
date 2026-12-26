shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// The mark under a skater: a solid ring for you, a broken one for the man a pass would go to.
uniform float target = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 1.9;
	float r = length(p);
	float w = fwidth(r);
	float ring = 1.0 - smoothstep(0.026 - w, 0.026 + w, abs(r - 0.74));
	float glow = exp(-pow((r - 0.70) / 0.13, 2.0)) * 0.30 * step(r, 0.78);
	float dash = smoothstep(-0.05, 0.05, sin(atan(p.y, p.x) * 8.0));
	vec3 you = vec3(0.10, 1.0, 0.45);
	ALBEDO = mix(you, vec3(1.0, 0.78, 0.15), target);
	ALPHA = max(ring * mix(0.95, dash * 0.85, target), glow * (1.0 - target));
}
