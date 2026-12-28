shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// The closing ring of a faceoff, and a thin one where it is going.
uniform float size = 5.0;
uniform float radius = 1.0;
uniform float least = 0.5;
uniform float full = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.2);

void fragment() {
	float r = length(UV - 0.5) * size;
	float w = fwidth(r);
	float closing = 1.0 - smoothstep(0.06 - w, 0.06 + w, abs(r - radius));
	float goal = (1.0 - smoothstep(0.02 - w, 0.02 + w, abs(r - least))) * 0.8;
	float inside = (1.0 - smoothstep(least - w, least + w, r)) * full * 0.55;
	ALBEDO = mix(vec3(1.0), tint, max(closing, full));
	ALPHA = max(max(closing, goal), inside);
}
