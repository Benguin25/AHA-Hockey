shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;

// See-through mesh of cords. Fades to an even haze when far away.
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

float cords(vec2 p) {
	vec2 g = p * 11.0;
	vec2 w = fwidth(g);
	vec2 d = abs(fract(g) - 0.5);
	vec2 l = smoothstep(vec2(0.42) - w, vec2(0.42) + w, d);
	float sharp = max(l.x, l.y);
	return mix(sharp, 0.3, clamp(max(w.x, w.y) * 1.5, 0.0, 1.0));
}

void fragment() {
	vec3 n = abs(normalize(cross(dFdx(spot), dFdy(spot))));
	vec2 p = n.x > n.y && n.x > n.z ? spot.yz : (n.y > n.z ? spot.xz : spot.xy);
	ALBEDO = vec3(0.97);
	ALPHA = cords(p) * 0.85;
}
