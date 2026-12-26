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
// Officials: black and white stripes, and an orange armband on the referee.
uniform float stripes = 0.0;
uniform float armband = 0.0;
// 1 leaves out his helmet and its strap.
uniform float bare_head = 0.0;
// Name and number for the back, and the crest for the front.
// 1 for a man drawn as a mirror image, so his print still reads the right way.
uniform float mirrored = 0.0;
uniform sampler2D back_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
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
	vec3 w = pow(faces, vec3(4.0)) + 0.0001;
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

void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	int part = int(UV2.y + 0.5);
	if (bare_head > 0.5 && (part == 6 || part == 9)) {
		discard;
	}
	vec3 m = vec3(abs(p.x), p.yz);
	vec3 c = main_colour;
	float rough = 0.86;
	float spec = 0.25;
	float metal = 0.0;
	float cloth = 0.0;
	float weave = 0.0;
	// Thread, crests and numbers stand up from the cloth.
	float raised = 0.0;

	if (part == 0) {
		cloth = 1.0;
		weave = 1.0;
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
			vec2 on = vec2(p.x * (1.0 - 2.0 * mirrored) / 0.40 + 0.5, (1.535 - p.y) / 0.40);
			vec4 ink = texture(back_print, on) * step(on.y, 0.99);
			c = mix(c, ink.rgb / max(ink.a, 0.001), ink.a);
			raised = ink.a;
			weave = 1.0 - 0.8 * ink.a;
		} else if (p.z < -0.05 && m.x < 0.16) {
			vec4 ink = texture(crest, vec2(0.5 - p.x * (1.0 - 2.0 * mirrored) / 0.25, (1.405 - p.y) / 0.25));
			c = mix(c, ink.rgb, ink.a);
			raised = ink.a;
			weave = 1.0 - 0.8 * ink.a;
		}
		// Seams: down the sides, round the shoulder and along the hem.
		float seam = band(p.z - 0.012, -0.0012, 0.0012) * step(m.x, 0.27) * step(p.y, 1.36) + band(m.x - 0.05 * (1.5 - p.y), 0.232, 0.2345) * step(1.36, p.y)
			+ band(p.y, 0.9185, 0.9205) + band(p.y, 0.9235, 0.9255) + band(down, 0.206, 0.208) * sleeve;
		c *= 1.0 - 0.35 * clamp(seam, 0.0, 1.0);
		c = mix(c, trim_colour, above(0.095 - length(vec2(p.x, p.z + 0.022)), 0.0) * step(1.555, p.y));
	} else if (part == 1) {
		cloth = 0.75;
		weave = 0.35;
		c = pants_colour;
		c = mix(c, trim_colour, band(p.z, -0.022, 0.022) * step(0.15, m.x));
		c = mix(c, accent_colour, band(p.z, -0.009, 0.009) * step(0.15, m.x) * (1.0 - stripes));
		rough = 0.62;
	} else if (part == 2) {
		cloth = 0.55;
		weave = 1.0;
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
		vec3 slope = crease.xyz * 0.62 * cloth + mesh.xyz * 0.22 * weave;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		float hx = dot(slope, dFdx(p)) + dFdx(raised) * 0.0016;
		float hy = dot(slope, dFdy(p)) + dFdy(raised) * 0.0016;
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (hx * r1 + hy * r2));
		fold = 1.0 - smoothstep(0.05, 0.45, crease.w);
		c *= 1.0 - 0.12 * fold * cloth;
		c *= 1.0 - 0.10 * weave * (1.0 - mesh.w);
		// Loose fibres catch the light round the edges.
		RIM = 0.18 * weave;
		RIM_TINT = 0.6;
	}
	float shade = COLOR.a;
	// The gloss of a helmet is not dirty in its grooves.
	shade = part == 6 ? mix(1.0, shade, 0.45) : shade;
	ALBEDO = c * mix(0.50, 1.0, shade);
	AO = shade;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
}
