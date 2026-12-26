shader_type spatial;
// Paints a hockey kit onto the skater model from bind-pose coordinates, so any
// team's colours, number and name work without new textures.
// UV = bind (x, y), UV2 = (bind z, part). COLOR = skin colour, alpha = baked shading.

uniform vec3 main_colour : source_color = vec3(0.03, 0.09, 0.25);
uniform vec3 trim_colour : source_color = vec3(0.95);
uniform vec3 accent_colour : source_color = vec3(0.9, 0.4, 0.1);
uniform vec3 pants_colour : source_color = vec3(0.03, 0.05, 0.12);
uniform vec3 helmet_colour : source_color = vec3(0.03, 0.09, 0.25);
uniform vec3 glove_colour : source_color = vec3(0.03, 0.05, 0.12);
uniform vec3 skin_tint = vec3(1.0);
// Officials: black and white stripes, and an orange armband on the referee.
uniform float stripes = 0.0;
uniform float armband = 0.0;
// Name and number for the back, and the crest for the front.
uniform sampler2D back_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D crest : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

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

float ripple(vec3 p) {
	vec3 q = p * 21.0;
	q += 1.4 * sin(q.yzx * 0.7 + vec3(0.3, 1.9, 4.1));
	float a = abs(sin(q.x + 0.6 * q.y)) + abs(sin(q.y * 0.9 - 0.5 * q.z + 2.0)) * 0.7;
	q = p * 47.0 + 1.1 * sin(q.zxy);
	return a + 0.35 * abs(sin(q.x + q.y * 0.6 + q.z));
}

void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	int part = int(UV2.y + 0.5);
	vec3 m = vec3(abs(p.x), p.yz);
	vec3 c = main_colour;
	float rough = 0.86;
	float spec = 0.25;
	float metal = 0.0;
	float cloth = 0.0;

	if (part == 0) {
		cloth = 1.0;
		vec3 fore = normalize(WRIST - ELBOW);
		vec3 upper = normalize(SHOULDER - ELBOW);
		float down = dot(m - ELBOW, fore);
		float sleeve = smoothstep(0.24, 0.27, m.x) * step(-0.09, down);
		float rise = p.y + 0.02 * smoothstep(0.0, 0.2, m.x);
		// Yoke across the shoulders, piped in trim.
		float yoke = above(rise + 0.10 * smoothstep(0.10, 0.02, m.x) * step(p.z, 0.0), 1.532);
		c = mix(c, accent_colour, yoke);
		c = mix(c, trim_colour, band(rise + 0.10 * smoothstep(0.10, 0.02, m.x) * step(p.z, 0.0), 1.514, 1.532));
		// Waist stripes.
		float low = 1.0 - smoothstep(0.24, 0.27, m.x) * step(1.15, p.y);
		c = mix(c, trim_colour, band(p.y, 0.968, 1.048) * low);
		c = mix(c, accent_colour, band(p.y, 0.988, 1.028) * low);
		// Sleeve stripes.
		c = mix(c, trim_colour, band(down, 0.052, 0.150) * sleeve);
		c = mix(c, accent_colour, band(down, 0.075, 0.127) * sleeve);
		if (stripes > 0.5) {
			float k = mix(p.x, down, sleeve) / 0.092 + 0.25;
			float w = fwidth(k) + 0.01;
			float saw = abs(fract(k) - 0.5);
			c = mix(vec3(0.015), vec3(0.86), smoothstep(0.25 - w, 0.25 + w, saw));
			c = mix(c, accent_colour, band(down, -0.085, -0.01) * sleeve * armband);
		}
		// Print on the back, crest on the chest.
		else if (p.z > 0.02 && m.x < 0.21) {
			vec4 ink = texture(back_print, vec2(p.x / 0.40 + 0.5, (1.535 - p.y) / 0.40));
			c = mix(c, ink.rgb / max(ink.a, 0.001), ink.a);
		} else if (p.z < -0.05 && m.x < 0.16) {
			vec4 ink = texture(crest, vec2(0.5 - p.x / 0.25, (1.405 - p.y) / 0.25));
			c = mix(c, ink.rgb, ink.a);
		}
		c = mix(c, trim_colour, above(p.y + 0.4 * abs(p.z + 0.02), 1.622) * step(m.x, 0.12));
	} else if (part == 1) {
		cloth = 0.6;
		c = pants_colour;
		c = mix(c, trim_colour, band(p.z, -0.022, 0.022) * step(0.15, m.x));
		c = mix(c, accent_colour, band(p.z, -0.009, 0.009) * step(0.15, m.x) * (1.0 - stripes));
		rough = 0.7;
	} else if (part == 2) {
		cloth = 0.7;
		c = mix(c, trim_colour, max(stripes, band(p.y, 0.33, 0.47)));
		c = mix(c, accent_colour, band(p.y, 0.365, 0.435) * (1.0 - stripes));
	} else if (part == 3) {
		c = vec3(0.022, 0.023, 0.027);
		float z = p.z - 0.02;
		c = mix(c, vec3(0.62), 0.8 * band(m.x - 0.135, -0.022, 0.022) * smoothstep(-0.02, -0.04, z) * step(-0.13, z) * step(0.13, p.y));
		c = mix(c, vec3(0.30, 0.31, 0.33), 0.7 * step(z, -0.165));
		c = mix(c, accent_colour * 0.8, 0.8 * band(p.y - 0.25 * z, 0.110, 0.122) * step(-0.14, z) * step(z, 0.05));
		rough = 0.38;
		spec = 0.5;
	} else if (part == 4) {
		c = vec3(0.75, 0.77, 0.80);
		metal = 1.0;
		rough = 0.22;
	} else if (part == 5) {
		c = mix(glove_colour, trim_colour, COLOR.r);
		c = mix(c, vec3(0.05), COLOR.g);
		rough = 0.62;
		spec = 0.35;
		cloth = 0.35;
	} else if (part == 6) {
		c = helmet_colour;
		rough = 0.24;
		spec = 0.5;
	} else if (part == 7) {
		c = COLOR.rgb;
		c = mix(c * skin_tint, c, step(0.76, c.b));
		// Black neck guard, so nothing bare shows where the collar opens.
		c = mix(vec3(0.018, 0.019, 0.023), c, above(p.y - 0.35 * p.z, 1.605));
		rough = 0.52;
		spec = 0.4;
	} else if (part == 8) {
		c = vec3(0.86, 0.87, 0.89);
		rough = 0.35;
	} else if (part == 10) {
		// Goalie pads: white, with team rolls.
		c = mix(vec3(0.84, 0.85, 0.86), accent_colour, clamp(COLOR.r, 0.0, 1.0));
		c = mix(c, main_colour * step(main_colour.r, 0.5) + trim_colour * step(0.5, main_colour.r), clamp(COLOR.g, 0.0, 1.0));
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

	// Cloth wrinkles as a bump, faded out once they are smaller than a pixel.
	if (cloth > 0.0) {
		float size = length(fwidth(p)) * 40.0;
		float height = ripple(p) * 0.0060 * cloth * (1.0 - smoothstep(0.5, 1.6, size));
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
		NORMAL = normalize(abs(det) * NORMAL - slope);
	}
	float shade = COLOR.a;
	ALBEDO = c * mix(0.55, 1.0, shade);
	AO = shade;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
}
