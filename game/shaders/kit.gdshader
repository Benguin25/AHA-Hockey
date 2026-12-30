shader_type spatial;
// Paints a hockey kit onto the skater model from bind-pose coordinates, so any
// team's colours, number and name work without new textures.
// UV = bind (x, y), UV2 = (bind z, part). COLOR = which way cloth faces in the
// bind pose, or paint on gloves and goalie gear. Alpha = baked shading.

uniform vec3 main_colour : source_color = vec3(0.03, 0.09, 0.25);
uniform vec3 trim_colour : source_color = vec3(0.95);
uniform vec3 accent_colour : source_color = vec3(0.9, 0.4, 0.1);
uniform vec3 pants_colour : source_color = vec3(0.03, 0.05, 0.12);
uniform vec3 helmet_colour : source_color = vec3(0.03, 0.09, 0.25);
uniform vec3 glove_colour : source_color = vec3(0.03, 0.05, 0.12);
// What is woven into a special jersey, as Jersey.Design numbers them. 0 is plain.
uniform int design = 0;
uniform vec3 second_colour : source_color = vec3(1.0);
// Officials: black and white stripes, and an orange armband on the referee.
uniform float stripes = 0.0;
uniform float armband = 0.0;
// 1 leaves out his helmet and its strap.
uniform float bare_head = 0.0;
// 1 leaves out his gloves and shows the fists in them.
uniform float bare_hands = 0.0;
// He was hit out of his skates: only his socks are left.
uniform float bare_feet = 0.0;
uniform vec3 skin_colour : source_color = vec3(0.6, 0.4, 0.3);
// Name and number for the back, and the crest for the front.
// 1 for a man drawn as a mirror image, so his print still reads the right way.
uniform float mirrored = 0.0;
uniform sampler2D back_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The captain's letter, high on the chest at his left side.
uniform float letter_there = 0.0;
uniform sampler2D letter_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D crest : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Creases and weave: red and green are how steep it is each way, blue the height.
uniform sampler2D cloth_page : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D knit_page : filter_linear_mipmap_anisotropic, repeat_enable;

const vec3 ELBOW = vec3(0.3801, 1.3167, -0.1017);
const vec3 WRIST = vec3(0.4625, 1.1655, -0.3161);
const vec3 SHOULDER = vec3(0.20, 1.52, 0.0);

float band(float x, float lo, float hi) {
	float w = fwidth(x) * 0.7 + 0.0008;
	return smoothstep(lo - w, lo + w, x) - smoothstep(hi - w, hi + w, x);
}

float above(float x, float at) {
	float w = fwidth(x) * 0.7 + 0.0008;
	return smoothstep(at - w, at + w, x);
}

// Reads a page from three sides and gives the slope in bind space, and the height.
vec4 relief(sampler2D page, vec3 p, vec3 faces, float size) {
	vec3 w = faces * faces;
	w = w * w + 0.0001;
	w /= w.x + w.y + w.z;
	vec3 a = texture(page, p.zy / size + 0.31).rgb;
	vec3 b = texture(page, p.xz / size + 0.67).rgb;
	vec3 c = texture(page, p.xy / size).rgb;
	vec2 sa = a.rg * 2.0 - 1.0;
	vec2 sb = b.rg * 2.0 - 1.0;
	vec2 sc = c.rg * 2.0 - 1.0;
	return vec4(vec3(0.0, sa.y, sa.x) * w.x + vec3(sb.x, 0.0, sb.y) * w.y + vec3(sc.x, sc.y, 0.0) * w.z,
		a.b * w.x + b.b * w.y + c.b * w.z);
}

float chance(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

// Broken into odd-shaped pieces: a number for this piece, and how far its edge is.
vec2 shards(vec2 at) {
	vec2 cell = floor(at);
	float near = 9.0;
	float after = 9.0;
	float mine = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float d = length(c + 0.1 + 0.8 * vec2(chance(c), chance(c + 19.7)) - at);
			if (d < near) {
				after = near;
				near = d;
				mine = chance(c + 5.3);
			} else {
				after = min(after, d);
			}
		}
	}
	return vec2(mine, after - near);
}

// The cloth of a special jersey. at.x goes round him in metres, at.y up from the
// hem, the cuff or the ankle. Alpha is how much of it shines by itself.
vec4 woven(vec2 at) {
	vec3 c = main_colour;
	float shine = 0.0;
	if (design == 1) {
		// Waves with pointed crests, one behind the other.
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			float swell = 1.0 - abs(sin(at.x * (15.0 + 3.0 * n) + n * 1.9));
			float top = 0.235 - 0.075 * n + 0.05 * swell * swell;
			c = mix(c, trim_colour, 1.0 - above(at.y, top + 0.009));
			c = mix(c, i == 0 ? second_colour : i == 1 ? mix(second_colour, accent_colour, 0.55) : accent_colour, 1.0 - above(at.y, top));
		}
	} else if (design == 2) {
		// A sash from his shoulder to his hip.
		float slant = at.x * 0.72 + (at.y - 0.31) * 0.69;
		c = mix(c, trim_colour, band(slant, -0.075, 0.075));
		c = mix(c, accent_colour, band(slant, -0.062, 0.062));
	} else if (design == 3) {
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			float k = at.x * (13.0 + 2.0 * n) + 0.22 * sin(at.y * 34.0 + n * 2.0) + n * 0.37;
			float tall = 0.6 + 0.4 * chance(vec2(floor(k), n));
			float tongue = pow(1.0 - abs(fract(k) - 0.5) * 2.0, 1.4) * tall;
			float top = (0.13 + 0.20 * tongue) * (1.0 - 0.30 * n);
			c = mix(c, i == 0 ? accent_colour * 0.55 : i == 1 ? accent_colour : second_colour, 1.0 - above(at.y, top));
		}
	} else if (design == 4) {
		// Lumberjack checks.
		vec2 k = at / 0.115 + vec2(0.25, 0.0);
		vec2 w = fwidth(k) + 0.004;
		vec2 dark = smoothstep(0.25 - w, 0.25 + w, abs(fract(k) - 0.5));
		c = mix(c, accent_colour, 0.5 * (dark.x + dark.y));
	} else if (design == 5) {
		float jag = abs(fract(at.x * 5.0) - 0.5) * 0.17 + 0.035 * step(0.5, fract(at.x * 10.0 + 0.25));
		c = mix(c, accent_colour, 1.0 - above(at.y - jag, 0.05));
		c = mix(c, trim_colour, band(at.y - jag, 0.095, 0.108));
		c = mix(c, accent_colour, band(at.y - jag, 0.108, 0.165));
	} else if (design == 6) {
		// The last light at the bottom, and stars above it.
		c = mix(second_colour, accent_colour, smoothstep(0.0, 0.16, at.y));
		c = mix(c, main_colour, smoothstep(0.10, 0.36, at.y));
		vec2 k = at / 0.034;
		vec2 cell = floor(k);
		float big = chance(cell + 3.1);
		float star = length(fract(k) - 0.25 - 0.5 * vec2(chance(cell), chance(cell + 7.7)));
		float w = fwidth(k.x) + 0.02;
		float lit = (1.0 - smoothstep(0.13 * big, 0.13 * big + w, star)) * step(0.45, big) * smoothstep(0.08, 0.25, at.y);
		c = mix(c, trim_colour, lit);
		shine = lit * 0.5;
	} else if (design == 7) {
		vec2 piece = shards(at / 0.105);
		c = mix(c, piece.x < 0.4 ? trim_colour : second_colour, piece.x < 0.4 ? 0.55 : (piece.x - 0.4) * 0.9);
		c = mix(c, trim_colour, 0.8 * (1.0 - above(piece.y, 0.035)));
	} else if (design == 8) {
		// Cracks full of melted iron, hottest at the bottom.
		float heat = 1.0 - smoothstep(0.02, 0.42, at.y);
		float edge = shards(at / 0.075).y;
		float w = fwidth(edge) + 0.02;
		float crack = 1.0 - smoothstep(0.17 * heat, 0.17 * heat + w, edge);
		crack *= smoothstep(0.0, 0.12, heat);
		c = mix(c, accent_colour, 0.35 * heat * heat);
		c = mix(c, mix(accent_colour, second_colour, heat * (1.0 - smoothstep(0.0, 0.12, edge))), crack);
		shine = crack * heat;
	} else if (design == 9) {
		// Slanted hoops, like a barber's pole.
		float k = (at.y + at.x * 0.45) / 0.15;
		float w = fwidth(k) + 0.004;
		float saw = abs(fract(k) - 0.5);
		c = mix(c, trim_colour, 1.0 - smoothstep(0.27 - w, 0.27 + w, saw));
		c = mix(c, accent_colour, 1.0 - smoothstep(0.21 - w, 0.21 + w, saw));
		c = mix(c, second_colour, 1.0 - smoothstep(0.07 - w, 0.07 + w, saw));
	} else if (design == 10) {
		vec2 k = at / vec2(0.082, 0.071);
		float row = floor(k.y);
		k.x += 0.5 * mod(row, 2.0);
		float far = length((fract(k) - 0.5) * vec2(0.082, 0.071));
		float w = fwidth(far) + 0.0005;
		c = mix(c, mod(row, 2.0) < 0.5 ? accent_colour : second_colour, 1.0 - smoothstep(0.022 - w, 0.022 + w, far));
	} else if (design == 11) {
		// Diamonds, with a thin line across them.
		vec2 k = at / vec2(0.125, 0.17);
		vec2 q = abs(fract(k) - 0.5);
		float w = fwidth(k.x) + fwidth(k.y) + 0.004;
		float side = mod(floor(k.x), 2.0);
		c = mix(c, mix(accent_colour, second_colour, side * 0.55), 1.0 - smoothstep(0.46 - w, 0.46 + w, q.x + q.y));
		vec2 o = abs(fract(k + 0.5) - 0.5);
		c = mix(c, trim_colour, 1.0 - smoothstep(0.018, 0.018 + w, abs(o.x + o.y - 0.5)));
	} else if (design == 12) {
		// Blots, one colour over the other.
		vec2 k = at * 21.0;
		float a = sin(k.x + 1.7 * sin(k.y * 0.9)) + sin(k.y * 1.3 + 1.4 * sin(k.x * 0.8 + 2.0));
		float b = sin(k.x * 1.2 + 4.0 + 1.5 * sin(k.y * 1.1 + 1.0)) + sin(k.y * 1.1 + 2.5 + 1.6 * sin(k.x * 0.9));
		float d = sin(k.x * 1.7 + 1.0 + 1.3 * sin(k.y * 1.6)) + sin(k.y * 1.9 + 5.0 + 1.2 * sin(k.x * 1.4));
		c = mix(c, accent_colour, above(a, 0.35));
		c = mix(c, second_colour, above(b, 0.65));
		c = mix(c, trim_colour, above(d, 1.35));
	} else if (design == 13) {
		vec2 k = at / 0.078;
		vec2 w = fwidth(k) + 0.004;
		vec2 on = smoothstep(0.25 - w * 0.5, 0.25 + w * 0.5, abs(fract(k * 0.5) - 0.5));
		c = mix(c, accent_colour, on.x + on.y - 2.0 * on.x * on.y);
		c = mix(c, second_colour, band(at.y, 0.0, 0.022));
	} else if (design == 14) {
		// Arrows, one on top of the other.
		float k = (at.y - abs(at.x) * 0.75) / 0.19;
		float w = fwidth(k) + 0.004;
		float saw = fract(k + 0.6);
		c = mix(c, trim_colour, smoothstep(0.42 - w, 0.42 + w, saw) - smoothstep(0.98 - w, 0.98, saw));
		c = mix(c, accent_colour, smoothstep(0.48 - w, 0.48 + w, saw) - smoothstep(0.92 - w, 0.92 + w, saw));
		c = mix(c, second_colour, smoothstep(0.66 - w, 0.66 + w, saw) - smoothstep(0.74 - w, 0.74 + w, saw));
	} else if (design == 15) {
		// One colour on his left, another on his right.
		c = mix(c, accent_colour, above(at.x, 0.0));
		c = mix(c, second_colour, band(at.x, -0.008, 0.008));
		c = mix(c, second_colour, band(at.y, 0.03, 0.045));
	} else if (design == 16) {
		// Rings of every size.
		vec2 k = at / 0.092;
		vec2 cell = floor(k);
		float big = 0.17 + 0.22 * chance(cell + 2.3);
		float far = length(fract(k) - 0.5 - 0.16 * (vec2(chance(cell), chance(cell + 7.7)) - 0.5));
		float w = fwidth(k.x) + fwidth(k.y) + 0.006;
		c = mix(c, chance(cell + 9.1) < 0.6 ? accent_colour : second_colour, 1.0 - smoothstep(big - w, big + w, far));
		c = mix(c, main_colour, 1.0 - smoothstep(big * 0.52 - w, big * 0.52 + w, far));
	}
	return vec4(c, shine);
}

// How far the hem and the cuffs hang behind him, and how hard the air flaps
// them (metres), in the space of the model. Set by Cloth.
uniform vec3 sway = vec3(0.0);
uniform float flap = 0.0;
uniform float flap_clock = 0.0;

// The loose parts of the sweater swing. It lies against him on the side it is
// pushed to, so only the other side goes all the way.
vec3 hang(vec3 at, vec3 p, vec3 out_way, inout vec3 normal) {
	float hem = 1.0 - smoothstep(0.89, 1.32, p.y);
	float arm = smoothstep(0.24, 0.30, abs(p.x));
	vec3 bind = vec3(abs(p.x), p.yz);
	// Along the arm: nothing at the shoulder, most below the elbow, held again by the glove.
	float down = dot(bind - ELBOW, normalize(WRIST - ELBOW));
	float slack = smoothstep(-0.14, 0.03, down) * (1.0 - smoothstep(0.10, 0.21, down)) * 0.45;
	float loose = mix(hem * hem, slack, arm);
	float far = length(sway);
	float free = far > 0.0001 ? smoothstep(-0.7, 0.6, dot(normal, sway / far)) : 1.0;
	at += sway * loose * mix(0.25, 1.0, free);
	// Folds run through it with the air.
	float round = p.x * 17.0 + p.z * 11.0;
	float wave = p.y * 21.0 + round + flap_clock;
	at += out_way * flap * loose * (sin(wave) + 0.6 * sin(wave * 0.53 - round * 1.7 + flap_clock * 0.4));
	normal = normalize(normal - vec3(0.0, 1.0, 0.0) * cos(wave) * flap * loose * 21.0);
	return at;
}

// His thighs would come through the front of the sweater, so its hem hangs a
// little wider and the shorts are tucked in under it.
void vertex() {
	int part = int(UV2.y + 0.5);
	if (part == 1) {
		VERTEX -= NORMAL * 0.07 * smoothstep(0.80, 0.90, UV.y);
	} else if (part == 0) {
		VERTEX += NORMAL * 0.022 * (1.0 - smoothstep(0.89, 1.02, UV.y));
		VERTEX = hang(VERTEX, vec3(UV, UV2.x), NORMAL, NORMAL);
	}
}

void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	int part = int(UV2.y + 0.5);
	if (bare_head > 0.5 && (part == 6 || part == 9)) {
		discard;
	}
	if (bare_feet > 0.5 && (part == 4 || part == 8)) {
		discard;
	}
	if (part == (bare_hands > 0.5 ? 5 : 13)) {
		discard;
	}
	vec3 m = vec3(abs(p.x), p.yz);
	vec3 c = main_colour;
	float rough = 0.86;
	float spec = 0.16;
	float metal = 0.0;
	float cloth = 0.0;
	float weave = 0.0;
	// Thread, crests and numbers stand up from the cloth.
	float raised = 0.0;
	float shine = 0.0;
	bool plain = design == 0;

	if (part == 0) {
		cloth = 1.0;
		weave = 1.0;
		vec3 fore = normalize(WRIST - ELBOW);
		vec3 upper = normalize(SHOULDER - ELBOW);
		float down = dot(m - ELBOW, fore);
		float sleeve = smoothstep(0.24, 0.27, m.x) * step(-0.09, down);
		float rise = p.y + 0.012 * smoothstep(0.05, 0.25, m.x);
		if (!plain) {
			vec3 round = normalize(cross(fore, vec3(0.0, 1.0, 0.0)));
			vec4 cloth_colour = woven(mix(vec2(p.x, p.y - 0.915), vec2(dot(m - ELBOW, round), 0.21 - down), sleeve));
			c = cloth_colour.rgb;
			shine = cloth_colour.a;
		}
		// Yoke across the shoulders, piped in trim.
		float yoke = above(rise, 1.532);
		float shoulders = plain || design == 1 || design == 3 || design == 5 ? 1.0 : 0.0;
		c = mix(c, accent_colour, yoke * shoulders);
		c = mix(c, trim_colour, shoulders * band(rise, 1.514, 1.532));
		// Waist stripes.
		float low = plain ? 1.0 - smoothstep(0.24, 0.27, m.x) * step(1.15, p.y) : 0.0;
		float cuffs = plain ? sleeve : 0.0;
		c = mix(c, trim_colour, band(p.y, 0.968, 1.048) * low);
		c = mix(c, accent_colour, band(p.y, 0.988, 1.028) * low);
		// Sleeve stripes.
		c = mix(c, trim_colour, band(down, 0.052, 0.150) * cuffs);
		c = mix(c, accent_colour, band(down, 0.075, 0.127) * cuffs);
		if (stripes > 0.5) {
			float k = mix(p.x, down, sleeve) / 0.092 + 0.25;
			float w = fwidth(k) + 0.01;
			float saw = abs(fract(k) - 0.5);
			c = mix(vec3(0.015), vec3(0.86), smoothstep(0.25 - w, 0.25 + w, saw));
			c = mix(c, accent_colour, band(down, -0.085, -0.01) * sleeve * armband);
		}
		// Print on the back, crest on the chest.
		else if (p.z > 0.02 && m.x < 0.21) {
			vec2 on = vec2(p.x * (1.0 - 2.0 * mirrored) / 0.40 + 0.5, (1.535 - p.y) / 0.40);
			vec4 ink = texture(back_print, on) * step(on.y, 0.99);
			c = mix(c, ink.rgb / max(ink.a, 0.001), ink.a);
			raised = ink.a;
			shine *= 1.0 - ink.a;
			weave = 1.0 - 0.8 * ink.a;
		} else if (p.z < -0.05 && m.x < 0.16) {
			float across = p.x * (1.0 - 2.0 * mirrored);
			vec4 ink = texture(crest, vec2(0.5 - across / 0.25, (1.405 - p.y) / 0.25));
			vec2 sewn = vec2(0.5 - (across + 0.105) / 0.075, (1.45 - p.y) / 0.075);
			vec4 letter = texture(letter_print, sewn) * letter_there * step(abs(sewn.x - 0.5), 0.49) * step(abs(sewn.y - 0.5), 0.49);
			ink = mix(ink, vec4(letter.rgb / max(letter.a, 0.001), 1.0), letter.a);
			c = mix(c, ink.rgb, ink.a);
			shine *= 1.0 - ink.a;
			raised = ink.a;
			weave = 1.0 - 0.8 * ink.a;
		}
		// Seams: down the sides, round the shoulder and along the hem.
		float seam = band(p.z - 0.012, -0.0012, 0.0012) * step(m.x, 0.27) * step(p.y, 1.36) + band(m.x - 0.05 * (1.5 - p.y), 0.232, 0.2345) * step(1.36, p.y)
			+ band(p.y, 0.8985, 0.9005) + band(p.y, 0.9035, 0.9055) + band(down, 0.206, 0.208) * sleeve;
		c *= 1.0 - 0.35 * clamp(seam, 0.0, 1.0);
		c = mix(c, trim_colour, above(0.0815 - length(vec2(p.x, p.z + 0.022)), 0.0) * step(1.555, p.y));
	} else if (part == 1) {
		cloth = 0.75;
		weave = 0.35;
		c = pants_colour;
		c = mix(c, trim_colour, band(p.z, -0.022, 0.022) * step(0.15, m.x));
		c = mix(c, accent_colour, band(p.z, -0.009, 0.009) * step(0.15, m.x) * (1.0 - stripes));
		// A stripe round the bottom of each leg.
		c = mix(c, trim_colour, band(p.y, 0.668, 0.690) * (1.0 - stripes));
		rough = 0.74;
	} else if (part == 2) {
		cloth = 0.55;
		weave = 1.0;
		if (plain) {
			c = mix(c, trim_colour, max(stripes, band(p.y, 0.33, 0.47)));
			c = mix(c, accent_colour, band(p.y, 0.365, 0.435) * (1.0 - stripes));
		} else if (design == 2) {
			c = mix(c, trim_colour, band(p.y, 0.33, 0.47));
			c = mix(c, accent_colour, band(p.y, 0.342, 0.458));
		} else {
			vec4 cloth_colour = woven(vec2(p.x, p.y - 0.12));
			c = cloth_colour.rgb;
			shine = cloth_colour.a;
		}
	} else if (part == 3) {
		c = vec3(0.022, 0.023, 0.027);
		float z = p.z - 0.02;
		c = mix(c, vec3(0.62), 0.8 * band(m.x - 0.135, -0.022, 0.022) * (1.0 - smoothstep(-0.04, -0.02, z)) * step(-0.13, z) * step(0.13, p.y));
		c = mix(c, vec3(0.050, 0.052, 0.058), step(z + 0.25 * p.y, -0.121));
		c = mix(c, accent_colour * 0.8, 0.8 * band(p.y - 0.25 * z, 0.110, 0.122) * step(-0.14, z) * step(z, 0.05));
		rough = 0.38;
		spec = 0.5;
		if (bare_feet > 0.5) {
			// White socks with a grey toe.
			c = mix(vec3(0.80, 0.80, 0.78), vec3(0.32), step(p.z, -0.14));
			rough = 0.95;
			spec = 0.1;
			weave = 1.0;
		}
	} else if (part == 4) {
		c = vec3(0.75, 0.77, 0.80);
		metal = 1.0;
		rough = 0.22;
	} else if (part == 5) {
		c = mix(glove_colour, glove_colour * 1.5 + 0.02, COLOR.r);
		c = mix(c, vec3(0.05), COLOR.g);
		rough = 0.62;
		spec = 0.35;
	} else if (part == 13) {
		c = skin_colour;
		rough = 0.55;
		spec = 0.35;
	} else if (part == 6) {
		c = helmet_colour;
		rough = 0.27;
		spec = 0.5;
		// The crest on both sides, and dark inside the vents.
		vec4 badge = texture(crest, vec2((p.z + 0.045) * -sign(p.x) * (1.0 - 2.0 * mirrored) / 0.052 + 0.5, (1.822 - p.y) / 0.052 + 0.5));
		c = mix(c, badge.rgb, badge.a * step(0.066, m.x) * (1.0 - stripes) * step(abs(p.z + 0.045), 0.026) * step(abs(p.y - 1.822), 0.026));
		c *= mix(0.08, 1.0, smoothstep(0.10, 0.28, COLOR.a));
	} else if (part == 8) {
		c = vec3(0.86, 0.87, 0.89);
		rough = 0.35;
	} else if (part == 10) {
		// Goalie pads: white, with team rolls.
		float lift = p.y - 0.175 - 0.5 * (m.x - 0.135);
		c = mix(vec3(0.84, 0.85, 0.86), accent_colour, max(band(p.y, 0.50, 0.738), band(lift, -0.032, 0.032)));
		c = mix(c, main_colour * step(main_colour.r, 0.5) + trim_colour * step(0.5, main_colour.r), max(above(p.z, -0.040), band(p.y, 0.738, 0.772)));
		rough = 0.5;
	} else if (part == 11) {
		// Catching glove, or the blocker when blue is set.
		c = mix(vec3(0.84, 0.85, 0.86), accent_colour, clamp(COLOR.r, 0.0, 1.0));
		c = mix(c, vec3(0.05), clamp(COLOR.g, 0.0, 1.0));
		rough = 0.5;
	} else if (part == 12) {
		// Mask: team colour swept back from the cage.
		c = mix(vec3(0.86), helmet_colour * step(helmet_colour.r, 0.5) + accent_colour * step(0.5, helmet_colour.r), above(p.z + 0.35 * (p.y - 1.79), -0.075));
		c = mix(c, accent_colour, band(p.z + 0.35 * (p.y - 1.79), -0.095, -0.075));
		rough = 0.22;
		spec = 0.5;
	} else {
		c = vec3(0.03);
	}

	float fold = 0.0;
	if (cloth > 0.0) {
		// How the picture moves over the cloth from pixel to pixel is smooth, so
		// this never turns to noise the way the slope of a height would.
		vec4 crease = relief(cloth_page, p, COLOR.rgb, 0.52);
		vec4 mesh = relief(knit_page, p, COLOR.rgb, 0.034);
		vec3 slope = crease.xyz * 0.42 * cloth + mesh.xyz * 0.22 * weave;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		// One pixel is a few millimetres, and that to the fourth power is nothing at all
		// on a graphics card that rounds more: the normal broke and the men glowed white.
		// So the pixel is made about 1 big first. The answer is the same.
		vec3 most = max(abs(dx), abs(dy));
		float zoom = 1.0 / max(max(most.x, max(most.y, most.z)), 0.00001);
		dx *= zoom;
		dy *= zoom;
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		float hx = (dot(slope, dFdx(p)) + dFdx(raised) * 0.0016) * zoom;
		float hy = (dot(slope, dFdy(p)) + dFdy(raised) * 0.0016) * zoom;
		vec3 bent = abs(det) * NORMAL - sign(det) * (hx * r1 + hy * r2);
		float long = dot(bent, bent);
		if (long > 0.0001) {
			NORMAL = bent / sqrt(long);
		}
		fold = 1.0 - smoothstep(0.05, 0.45, crease.w);
		c *= 1.0 - 0.12 * fold * cloth;
		c *= 1.0 - 0.10 * weave * (1.0 - mesh.w);
		// Loose fibres catch the light round the edges.
		RIM = 0.06 * weave;
		RIM_TINT = 0.9;
	}
	float shade = COLOR.a;
	// The gloss of a helmet is not dirty in its grooves.
	shade = part == 6 ? mix(1.0, shade, 0.45) : shade;
	ALBEDO = c * mix(0.50, 1.0, shade);
	EMISSION = c * shine * 0.8;
	AO = shade;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
}
