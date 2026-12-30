shader_type spatial;
// One person in the crowd. COLOR.r picks skin, top, trousers, shoes or hair, and
// INSTANCE_CUSTOM is four random numbers that dress him.
// UV and UV2 are where each spot was before he sat down (see tools/models/fans.py).
// COLOR.g is how much of him moves when he shifts about.
uniform vec3 team_colour : source_color = vec3(0.05, 0.2, 0.5);
uniform vec3 team_trim : source_color = vec3(0.9);
uniform vec3 away_colour : source_color = vec3(0.6, 0.05, 0.1);
// 0 sitting quietly, 1 going wild. Home fans and everyone else, then away fans.
uniform float home_noise = 0.0;
uniform float away_noise = 0.0;
// How silly they are, 0 to 1. Some of them jump way too high.
uniform float bounce = 0.0;
// True for the people drawn on their feet. Each of them has a twin in a seat,
// and only one of the two is ever shown.
uniform bool standing = false;
// For somebody with joints of his own (MovingFan): the four numbers that dress him, and how
// surprised he looks.
uniform vec4 own = vec4(-1.0);
uniform float shock = 0.0;

// Whether the crowd wears the team's T-shirts, and in what order (RinkLook.Crowd).
uniform int dressed = 0;
uniform vec3 shirt_one : source_color = vec3(1.0);
uniform vec3 shirt_two : source_color = vec3(1.0);
uniform vec2 half_size = vec2(13.0, 30.0);

varying flat vec4 shirt;
varying flat vec4 who;
varying vec3 body;
varying vec3 place;
varying flat float flash;

vec3 pick(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.25 ? a : t < 0.5 ? b : t < 0.75 ? c : d;
}

void vertex() {
	who = own.x >= 0.0 ? own : INSTANCE_CUSTOM;
	vec3 seat = MODEL_MATRIX[3].xyz;
	float along = abs(seat.x) / half_size.x > abs(seat.z) / half_size.y ? seat.z : seat.x;
	float row = floor((seat.y + 0.1) / 0.4);
	bool second = false;
	if (dressed == 2) {
		second = mod(floor(along / 8.0), 2.0) > 0.5;
	} else if (dressed == 3) {
		second = mod(floor(row / 3.0), 2.0) > 0.5;
	} else if (dressed == 4) {
		second = mod(floor(along / 3.2), 2.0) > 0.5;
	} else if (dressed == 5) {
		second = mod(floor(along / 3.2) + floor(row / 4.0), 2.0) > 0.5;
	}
	// A few forgot theirs, and nobody sits in the away team's jersey with it on.
	bool wears = dressed > 0 && fract(who.y * 13.0) < 0.86 && !(who.x >= 0.40 && who.x < 0.44);
	shirt = vec4(second ? shirt_two : shirt_one, wears ? 1.0 : 0.0);
	body = VERTEX;
	float rate = 0.7 + who.x * 0.9;
	float beat = TIME * rate + who.y * 40.0;
	float sway = sin(beat) * 0.018 + sin(beat * 2.3 + who.z * 9.0) * 0.008;
	if (own.x < 0.0) {
		VERTEX.x += sway * COLOR.g;
		VERTEX.z += sin(beat * 0.6 + who.w * 20.0) * 0.022 * COLOR.g;
	}
	bool away = who.x >= 0.40 && who.x < 0.44;
	float noise = min(away ? away_noise : home_noise, 1.0);
	// The quick ones are up for a good save, the slow ones only for a goal.
	float slow = mix(0.40, 0.95, fract(who.y * 7.0));
	bool up = who.z >= 0.5 && noise > slow;
	float jump = abs(sin(TIME * (5.5 + who.x * 3.0) + who.y * 20.0));
	if (own.x >= 0.0) {
		up = standing;
	} else if (standing) {
		VERTEX.y *= mix(0.72, 1.0, smoothstep(slow, slow + 0.05, noise));
		float mad = step(1.0 - 0.45 * bounce, fract(who.y * 23.0)) * step(0.01, bounce);
		float high = abs(sin(TIME * (2.6 + who.x) + who.y * 20.0)) * mix(1.2, 3.0, fract(who.w * 11.0));
		VERTEX.y += mix(jump * 0.16, high, mad) * smoothstep(0.55, 1.0, noise);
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

// The same line the hair of the model starts at.
float hair_line(float back, float woman) {
	float line = 0.062 - 0.10 * smoothstep(0.045, 0.10, back) - 0.07 * smoothstep(0.10, 0.15, back);
	return line - 0.11 * smoothstep(0.075, 0.12, back) * woman;
}

float blob(vec2 p, vec2 centre, vec2 size) {
	return 1.0 - smoothstep(0.75, 1.15, length((p - centre) / size));
}

// Eyes, brows, nose, mouth and beard, painted on the front of the head.
vec3 face(vec3 skin, vec3 hair, vec2 p, float back, float woman) {
	float front = smoothstep(0.075, 0.035, back);
	vec2 side = vec2(abs(p.x), p.y);
	vec3 c = skin;
	c *= 1.0 - 0.35 * blob(side, vec2(0.032, 0.004), vec2(0.021, 0.013)) * front;
	c = mix(c, vec3(0.62, 0.60, 0.57), blob(side, vec2(0.032, 0.0), vec2(0.0125, 0.0052 + 0.0075 * shock)) * front);
	c = mix(c, vec3(0.03, 0.022, 0.018), blob(side, vec2(0.032, 0.0), vec2(0.0058, 0.0060)) * front);
	c = mix(c, hair * 0.6, 0.8 * blob(side, vec2(0.033, 0.0205 + 0.013 * shock - 0.10 * abs(side.x - 0.033)), vec2(0.019, 0.0042 - 0.0012 * woman)) * front);
	c *= 1.0 - 0.28 * blob(side, vec2(0.009, -0.046), vec2(0.010, 0.006)) * front;
	c *= 1.0 + 0.10 * blob(p, vec2(0.0, -0.022), vec2(0.007, 0.024)) * front;
	c = mix(c, c * vec3(1.18, 0.86, 0.84), 0.6 * blob(side, vec2(0.043, -0.040), vec2(0.020, 0.016)) * front);
	if (woman < 0.5 && fract(who.w * 17.0) > 0.55) {
		// A beard, or a few days without a razor.
		float beard = smoothstep(-0.045, -0.062, p.y - 0.25 * max(side.x - 0.035, 0.0)) * smoothstep(-0.135, -0.115, p.y) * smoothstep(0.10, 0.08, back);
		c = mix(c, hair * 0.8, beard * (fract(who.w * 53.0) > 0.5 ? 0.80 : 0.35));
	}
	vec3 lips = skin * mix(vec3(0.80, 0.52, 0.50), vec3(0.95, 0.36, 0.36), woman);
	c = mix(c, lips, blob(p, vec2(0.0, -0.0715 - 0.006 * shock), vec2(0.024 - 0.003 * shock, 0.0075 + 0.019 * shock)) * front);
	c = mix(c, vec3(0.035, 0.008, 0.01), blob(p, vec2(0.0, -0.0775), vec2(0.0165, 0.0185)) * front * smoothstep(0.1, 0.5, shock));
	c *= 1.0 - 0.55 * (1.0 - shock) * blob(p, vec2(0.0, -0.0705), vec2(0.022, 0.0016)) * front;
	return c;
}

// Creases, so a shirt is not one flat colour.
float creases(vec3 p) {
	float a = sin(p.x * 23.0 + 5.0 * sin(p.y * 9.0 + who.y * 30.0) + who.z * 20.0);
	float b = sin(p.y * 38.0 + 4.0 * sin(p.x * 13.0 + who.x * 40.0));
	return 1.0 + 0.09 * a * b + 0.05 * b;
}

void fragment() {
	int part = int(COLOR.r * 4.0 + 0.5);
	// Where this spot is when he stands up straight: across, up from the eyes, back.
	vec3 rest = vec3(UV.x, UV.y, UV2.x);
	float woman = step(0.5, COLOR.b);
	// None of the small things show from across the rink.
	float near = 1.0 - smoothstep(14.0, 24.0, -VERTEX.z);
	bool on_front = rest.z < 0.09;
	bool on_body = abs(rest.x) < 0.20;
	vec3 hair = pick(fract(who.z * 2.0), vec3(0.025, 0.018, 0.014), vec3(0.10, 0.05, 0.025), vec3(0.30, 0.19, 0.08), vec3(0.05, 0.035, 0.03));
	bool hat = fract(who.z * 37.0) > 0.70;
	bool on_head = rest.y > -0.115 && abs(rest.x) < 0.14 || part == 4;
	if (on_head) {
		part = rest.y > hair_line(rest.z, woman) ? 4 : 0;
	}
	vec3 c;
	if (part == 0) {
		c = pick(who.w, vec3(0.62, 0.40, 0.30), vec3(0.70, 0.47, 0.36), vec3(0.46, 0.28, 0.19), vec3(0.17, 0.09, 0.06));
		if (on_head) {
			c = mix(c, face(c, hair, rest.xy, rest.z, woman), near);
		}
	} else if (part == 1) {
		float kind = who.x;
		float crease = creases(rest);
		if (shirt.a > 0.5) {
			c = shirt.rgb;
		} else if (kind < 0.44) {
			// A jersey: stripes round the waist and sleeves, a crest, and a yoke on some.
			vec3 main = kind < 0.31 ? team_colour * 0.75 : kind < 0.40 ? team_trim : away_colour * 0.7;
			vec3 trim = kind < 0.31 ? team_trim * 0.85 : kind < 0.40 ? team_colour : vec3(0.72);
			c = main;
			float sleeve = abs(rest.x) - 0.36;
			float waist = UV2.y - 0.03;
			float band = on_body ? waist : sleeve;
			c = mix(c, trim, step(0.0, band) * step(band, 0.085));
			c = mix(c, main * 0.35, step(0.026, band) * step(band, 0.058) * near);
			c = mix(c, trim, step(-0.225, rest.y) * step(0.5, fract(who.w * 31.0)));
			if (on_front && on_body) {
				float mark = length((rest.xy - vec2(0.0, -0.40)) * vec2(1.0, 0.92));
				c = mix(c, trim, (1.0 - smoothstep(0.082, 0.086, mark)) * near);
				c = mix(c, main * 0.6, (1.0 - smoothstep(0.066, 0.070, mark)) * near);
				// A puck in a ring.
				float puck = length((rest.xy - vec2(0.0, -0.40)) * vec2(1.0, 1.7));
				c = mix(c, trim, (1.0 - smoothstep(0.040, 0.044, puck)) * near);
			}
		} else {
			vec3 plain = pick(fract(kind * 13.0), vec3(0.03, 0.03, 0.035), vec3(0.16, 0.17, 0.19), vec3(0.42, 0.41, 0.38), vec3(0.07, 0.10, 0.16));
			vec3 bright = pick(fract(kind * 29.0), vec3(0.30, 0.05, 0.04), vec3(0.10, 0.16, 0.08), vec3(0.55, 0.55, 0.56), vec3(0.26, 0.17, 0.09));
			c = mix(plain, bright, step(0.72, fract(kind * 71.0)));
			float middle = abs(rest.x);
			if (fract(kind * 47.0) > 0.5) {
				// Open jacket over a light shirt, with a dark edge.
				float open = 0.030 + 0.05 * smoothstep(-0.50, -0.20, rest.y);
				if (on_front) {
					c = mix(c, c * 0.45, step(middle, open + 0.012) * near);
					c = mix(c, vec3(0.5), step(middle, open));
				}
			} else if (on_front && on_body) {
				// A hoodie: strings and a big pocket.
				c = mix(c, vec3(0.60), step(abs(middle - 0.030), 0.0035) * step(-0.36, rest.y) * near);
				float pocket = max(middle - 0.13, abs(UV2.y - 0.13) - 0.075);
				c *= 1.0 - 0.45 * (1.0 - smoothstep(0.002, 0.006, abs(pocket))) * near;
			}
			// Cuffs and hem.
			c *= 1.0 - 0.30 * step(UV2.y, 0.035) * float(on_body) * near;
		}
		c *= mix(1.0, crease, near);
		if (fract(who.y * 23.0) > 0.72 && rest.y > -0.235 && abs(rest.x) < 0.13) {
			// A scarf in the team's colours.
			c = mix(team_colour, team_trim, step(0.5, fract(rest.x * 14.0 + rest.y * 5.0)));
		}
	} else if (part == 2) {
		c = pick(who.y, vec3(0.035, 0.05, 0.10), vec3(0.025, 0.025, 0.03), vec3(0.09, 0.13, 0.22), vec3(0.22, 0.17, 0.11));
		// Worn lighter on top of the thighs, with a seam down the side.
		c *= mix(1.0, creases(rest * 1.4) * (1.0 + 0.35 * smoothstep(0.10, 0.02, rest.z)), near);
	} else if (part == 3) {
		c = mix(vec3(0.03), vec3(0.5), step(0.7, who.y));
	} else {
		c = hair * mix(1.0, 0.75 + 0.5 * fract(sin(floor(rest.x * 260.0) * 12.9898) * 43758.5), 0.6 * near);
		// Some wear a team hat, with a turned-up edge.
		if (hat) {
			vec3 knit = mix(team_colour, team_trim, step(0.9, fract(who.z * 91.0)));
			vec3 edge = mix(team_trim, team_colour, step(0.9, fract(who.z * 91.0)));
			float above = rest.y - hair_line(rest.z, 0.0);
			c = mix(knit, edge, step(above, 0.032) * step(0.0, above));
			c *= 1.0 - 0.18 * step(0.5, fract(rest.x * 90.0)) * near;
			if (above < 0.0) {
				c = hair;
			}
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
