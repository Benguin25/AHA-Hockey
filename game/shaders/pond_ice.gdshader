shader_type spatial;
render_mode cull_disabled;
// A frozen pond: dark, clear ice with white cracks in it and snow blown over it.

uniform vec2 half_size;
uniform float corner;
uniform float goal_z;
uniform float crease_r;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
// What the skates have done. R: cuts. G: snow.
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;

varying vec2 spot;

void vertex() {
	spot = VERTEX.xz;
}

vec2 toss(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(toss(i).x, toss(i + vec2(1, 0)).x, f.x), mix(toss(i + vec2(0, 1)).x, toss(i + vec2(1, 1)).x, f.x), f.y);
}

// How far it is to the edge between two plates of ice.
float crack(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float near = 8.0;
	float next = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = vec2(float(x), float(y));
			float d = length(to + toss(cell + to) - f);
			if (d < near) {
				next = near;
				near = d;
			} else {
				next = min(next, d);
			}
		}
	}
	return next - near;
}

float boards(vec2 p) {
	vec2 q = abs(p) - (half_size - corner);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
}

void fragment() {
	float edge = boards(spot);
	vec2 bent = spot + (vec2(noise(spot * 0.5), noise(spot * 0.5 + 9.0)) - 0.5) * 1.6;
	float big = crack(bent / 7.5);
	float small = crack(bent / 2.3 + 4.0);
	float w = fwidth(spot.x) + fwidth(spot.y);
	float lines = (1.0 - smoothstep(0.0, 0.012 + w * 0.15, big)) * 0.75;
	lines = max(lines, (1.0 - smoothstep(0.0, 0.02 + w * 0.4, small)) * 0.28 * smoothstep(0.45, 0.7, noise(spot * 0.16 + 3.0)));
	float cloud = noise(spot * 0.22) * 0.6 + noise(spot * 0.7) * 0.3 + noise(spot * 2.1) * 0.1;

	vec3 worn = texture(wear, spot / 14.0).rgb;
	vec2 cut = texture(marks, spot / (half_size * 2.0) + 0.5).rg;
	float scratch = max(worn.r * 0.4, cut.r);

	vec3 ice = mix(vec3(0.20, 0.34, 0.42), vec3(0.46, 0.60, 0.67), cloud);
	ice = mix(ice, vec3(0.86, 0.93, 0.97), lines);
	ice = mix(ice, vec3(0.92, 0.96, 1.0), scratch * 0.55);
	// Two lines somebody sprayed on, so there is something to score over.
	vec2 a = abs(spot);
	float out_z = goal_z - a.y;
	float crease = max(length(vec2(a.x, out_z)) - crease_r, -out_z);
	float paint = (1.0 - smoothstep(0.03, 0.05, abs(a.y - goal_z))) * step(a.x, 2.4);
	paint = max(paint, (1.0 - smoothstep(0.025, 0.05, abs(crease))) * step(-0.03, out_z));
	paint *= 0.55 + 0.45 * noise(spot * 9.0);
	ice = mix(ice, vec3(0.62, 0.05, 0.05), paint * 0.85);
	// Snow blown over it in streaks, thicker by the banks.
	float drift = noise(spot * vec2(0.5, 0.16) + 20.0) * 0.6 + noise(spot * vec2(1.7, 0.6)) * 0.4;
	float snow = smoothstep(0.62, 0.86, drift) * 0.55 + smoothstep(-1.5, 0.3, edge + drift * 1.1) * 0.8;
	snow = clamp(snow + cut.g * 0.7, 0.0, 1.0);
	// The bank throws a shade on the ice, which shows where it ends.
	ALBEDO = mix(ice, vec3(0.88, 0.92, 0.98), snow) * mix(0.55, 1.0, smoothstep(-0.02, 0.55, -edge));
	// Rough enough that a lamp is a gleam and not a white hole in the picture.
	ROUGHNESS = mix(0.45, 0.9, max(snow, scratch * 0.6));
	SPECULAR = 0.3;
}
