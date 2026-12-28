shader_type spatial;
render_mode unshaded, cull_disabled;
// A row of lit boxes behind dark glass. UV = (metres along, 0 to 1 up).
uniform vec3 light : source_color = vec3(1.0);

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
	// People at the front, dark against the room, and a television at the back.
	for (int i = 0; i < 5; i++) {
		float luck2 = fract(sin(room * 17.3 + float(i) * 57.1) * 951.3);
		vec2 q = vec2((x - (float(i) + 0.3 + 0.4 * luck2) / 5.0) * 4.2, (UV.y - 0.30) * 2.1);
		q.x += sin(TIME * (0.4 + luck2) + float(i) * 9.0) * 0.02;
		float head = length(q - vec2(0.0, 0.62 + 0.12 * luck2)) - 0.12;
		float chest = length(max(abs(q - vec2(0.0, 0.20)) - vec2(0.13, 0.20 + 0.10 * luck2), 0.0)) - 0.09;
		float man = step(luck2, 0.8) * (1.0 - smoothstep(-0.02, 0.03, min(head, chest)));
		c = mix(c, vec3(0.018, 0.016, 0.018) + warm * 0.10, man);
	}
	vec2 tv = abs(vec2(fract(x + luck * 0.5) - 0.5, UV.y - 0.80)) - vec2(0.09, 0.09);
	c = mix(c, vec3(0.25, 0.42, 0.60) * (0.8 + 0.2 * sin(TIME * 2.0 + room)), step(max(tv.x, tv.y), 0.0) * step(0.3, luck));
	c *= 0.62 * light;
	ALBEDO = c + vec3(0.008, 0.010, 0.014);
}
