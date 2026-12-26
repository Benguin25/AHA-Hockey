shader_type spatial;
// One person in the crowd. COLOR.r picks skin, top, trousers, shoes or hair, and
// INSTANCE_CUSTOM is four random numbers that dress him.
// COLOR.g is how much of him moves when he shifts about.
uniform vec3 team_colour : source_color = vec3(0.05, 0.2, 0.5);
uniform vec3 team_trim : source_color = vec3(0.9);
uniform vec3 away_colour : source_color = vec3(0.6, 0.05, 0.1);
// 0 sitting quietly, 1 going wild. Home fans and everyone else, then away fans.
uniform float home_noise = 0.0;
uniform float away_noise = 0.0;
// True for the people drawn on their feet. Each of them has a twin in a seat,
// and only one of the two is ever shown.
uniform bool standing = false;

varying flat vec4 who;
varying vec3 body;
varying vec3 place;
varying flat float flash;

vec3 pick(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.25 ? a : t < 0.5 ? b : t < 0.75 ? c : d;
}

void vertex() {
	who = INSTANCE_CUSTOM;
	body = VERTEX;
	float rate = 0.7 + who.x * 0.9;
	float beat = TIME * rate + who.y * 40.0;
	float sway = sin(beat) * 0.018 + sin(beat * 2.3 + who.z * 9.0) * 0.008;
	VERTEX.x += sway * COLOR.g;
	VERTEX.z += sin(beat * 0.6 + who.w * 20.0) * 0.022 * COLOR.g;
	bool away = who.x >= 0.40 && who.x < 0.44;
	float noise = min(away ? away_noise : home_noise, 1.0);
	// The quick ones are up for a good save, the slow ones only for a goal.
	float slow = mix(0.40, 0.95, fract(who.y * 7.0));
	bool up = who.z >= 0.5 && noise > slow;
	float jump = abs(sin(TIME * (5.5 + who.x * 3.0) + who.y * 20.0));
	if (standing) {
		VERTEX.y *= mix(0.72, 1.0, smoothstep(slow, slow + 0.05, noise));
		VERTEX.y += jump * 0.16 * smoothstep(0.55, 1.0, noise);
		VERTEX.x += sin(TIME * 4.0 + who.y * 30.0) * 0.09 * smoothstep(1.2, 1.9, body.y);
		VERTEX.z -= 0.16;
	} else {
		VERTEX.y += jump * 0.05 * noise * COLOR.g;
	}
	if (up != standing) {
		VERTEX = vec3(0.0);
	}
	flash = noise > 0.5 && fract(sin(dot(vec2(floor(TIME * 9.0), who.y * 91.0), vec2(12.99, 78.23))) * 43758.5) > 0.9975 ? 1.0 : 0.0;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int part = int(COLOR.r * 4.0 + 0.5);
	vec3 c;
	if (part == 0) {
		c = pick(who.w, vec3(0.62, 0.40, 0.30), vec3(0.70, 0.47, 0.36), vec3(0.46, 0.28, 0.19), vec3(0.17, 0.09, 0.06));
	} else if (part == 1) {
		float kind = who.x;
		if (kind < 0.40) {
			// Home jersey with a stripe round the waist and sleeves.
			c = team_colour * 0.75;
			float stripe = step(0.62, body.y) * step(body.y, 0.72);
			c = mix(c, team_trim, stripe * 0.85);
			if (kind > 0.31) {
				c = mix(team_trim, team_colour, stripe);
			}
		} else if (kind < 0.44) {
			c = away_colour * 0.7;
		} else {
			vec3 plain = pick(fract(kind * 13.0), vec3(0.03, 0.03, 0.035), vec3(0.16, 0.17, 0.19), vec3(0.42, 0.41, 0.38), vec3(0.07, 0.10, 0.16));
			vec3 bright = pick(fract(kind * 29.0), vec3(0.30, 0.05, 0.04), vec3(0.10, 0.16, 0.08), vec3(0.55, 0.55, 0.56), vec3(0.26, 0.17, 0.09));
			c = mix(plain, bright, step(0.72, fract(kind * 71.0)));
			// Open jacket over a light shirt.
			c = mix(c, vec3(0.5), step(abs(body.x), 0.035) * step(body.z, -0.05) * step(0.5, fract(kind * 47.0)));
		}
	} else if (part == 2) {
		c = pick(who.y, vec3(0.035, 0.05, 0.10), vec3(0.025, 0.025, 0.03), vec3(0.09, 0.13, 0.22), vec3(0.22, 0.17, 0.11));
	} else if (part == 3) {
		c = mix(vec3(0.03), vec3(0.5), step(0.7, who.y));
	} else {
		c = pick(fract(who.z * 2.0), vec3(0.025, 0.018, 0.014), vec3(0.10, 0.05, 0.025), vec3(0.30, 0.19, 0.08), vec3(0.05, 0.035, 0.03));
		// Some wear a team hat.
		if (fract(who.z * 37.0) > 0.70) {
			c = mix(team_colour, team_trim, step(0.9, fract(who.z * 91.0)));
		}
	}
	// The lights point at the ice: people further back sit in the dark.
	float back = clamp((place.y - 0.5) / 9.0, 0.0, 1.0);
	ALBEDO = c * COLOR.a * mix(1.0, 0.42, back);
	// Phones and cameras.
	EMISSION = vec3(6.0) * flash * step(1.0, body.y) * step(3.5, float(part));
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
