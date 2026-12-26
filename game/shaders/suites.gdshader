shader_type spatial;
render_mode unshaded, cull_disabled;
// A row of lit boxes behind dark glass. UV = (metres along, 0 to 1 up).
void fragment() {
	float room = floor(UV.x / 4.2);
	float x = fract(UV.x / 4.2);
	float luck = fract(sin(room * 91.7) * 437.5);
	vec3 warm = mix(vec3(0.30, 0.19, 0.09), vec3(0.16, 0.17, 0.20), step(0.7, luck));
	float lit = (0.35 + 0.65 * UV.y) * (0.6 + 0.6 * luck);
	vec3 c = warm * lit;
	float w = fwidth(x) + 0.004;
	c *= smoothstep(0.02, 0.02 + w, x) * smoothstep(0.02, 0.02 + w, 1.0 - x);
	c *= 0.55 + 0.45 * smoothstep(0.30, 0.34, UV.y);
	ALBEDO = c + vec3(0.008, 0.010, 0.014);
}
