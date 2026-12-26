shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// The mark on the ice under a skater. You: a thin ring with a tip that points
// where he faces. The man a pass would go to: four short dashes.
uniform float target = 0.0;
uniform vec3 you : source_color = vec3(0.02, 0.42, 0.95);

void fragment() {
	vec2 p = (UV - 0.5) * 1.9;
	float r = length(p);
	float w = fwidth(r);
	float ring = 1.0 - smoothstep(0.030 - w, 0.030 + w, abs(r - 0.60));
	float tip = 1.0 - smoothstep(-w, w, max(abs(p.x) - (p.y + 0.86) * 0.62, p.y + 0.66));
	float dash = smoothstep(-0.05, 0.05, cos(atan(p.y, p.x) * 4.0) - 0.1);
	ALBEDO = mix(you, vec3(1.0, 0.50, 0.04), target);
	ALPHA = mix(max(ring * 0.95, tip * 0.95), ring * dash, target);
}
