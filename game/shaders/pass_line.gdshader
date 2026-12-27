shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// Dashes along the ice from the puck to where a pass would go.
uniform float long = 5.0;

void fragment() {
	// From the puck, in metres.
	float at = (1.0 - UV.y) * long;
	float w = fwidth(at) + 0.001;
	float dash = smoothstep(0.0, w, 0.32 - abs(mod(at, 0.95) - 0.475));
	float ends = smoothstep(0.3, 0.9, at) * smoothstep(0.0, 0.35, long - at);
	ALBEDO = vec3(0.0, 0.16, 0.62);
	ALPHA = dash * ends * 0.6;
}
