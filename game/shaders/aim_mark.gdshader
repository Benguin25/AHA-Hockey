shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, shadows_disabled;
// Where a shot or pass is aimed: a dot in a broken ring, always facing you.
uniform vec3 ink : source_color = vec3(0.0, 0.16, 0.62);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float w = fwidth(r);
	float mark = 1.0 - smoothstep(0.17 - w, 0.17 + w, r);
	float gap = smoothstep(-0.05, 0.05, abs(sin(atan(p.y, p.x) * 2.0)) - 0.35);
	mark = max(mark, (1.0 - smoothstep(0.10 - w, 0.10 + w, abs(r - 0.72))) * gap);
	float edge = (1.0 - smoothstep(0.17 - w, 0.17 + w, abs(r - 0.72))) * 0.75;
	ALBEDO = mix(vec3(1.0), ink, mark);
	ALPHA = max(mark * 0.95, edge);
}
