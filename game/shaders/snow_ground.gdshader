shader_type spatial;
// Snow that has lain for a while: soft bumps, a little blue in the shade, and glitter up close.

varying vec3 at;

float toss(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(toss(i), toss(i + vec2(1, 0)), f.x), mix(toss(i + vec2(0, 1)), toss(i + vec2(1, 1)), f.x), f.y);
}

float bumps(vec2 p) {
	return noise(p * 1.4) * 0.6 + noise(p * 3.7) * 0.28 + noise(p * 9.0) * 0.12;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = bumps(at.xz);
	vec2 lean = vec2(bumps(at.xz + vec2(0.12, 0.0)) - h, bumps(at.xz + vec2(0.0, 0.12)) - h) * 3.2;
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(-lean.x, 0.0, -lean.y) * exp(-length(VERTEX) * 0.02));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = mix(vec3(0.62, 0.71, 0.86), vec3(0.90, 0.93, 0.98), smoothstep(0.25, 0.75, h));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	float glint = step(0.9985, toss(floor(at.xz * 60.0))) * exp(-length(VERTEX) * 0.12);
	EMISSION = vec3(glint * 0.7);
}
