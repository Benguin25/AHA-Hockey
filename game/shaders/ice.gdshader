shader_type spatial;
render_mode cull_disabled;
// Real rink ice: painted markings under a scratched, half-shiny surface that
// mirrors the lamps and the boards.
#include "res://game/shaders/arena_light.gdshaderinc"

uniform vec2 half_size;
uniform float corner;
uniform float goal_z;
uniform float blue_z;
uniform float circle_r;
uniform float dot_x;
uniform float end_dot_z;
uniform float neutral_dot_z;
uniform float crease_r;
uniform float board_height = 1.07;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
// What the skates have done this period. R: cuts. G: snow.
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ice_ads : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D centre_crest : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

// What it reflects, upside down, from IceMirror. Alpha is where anything is.
uniform sampler2D mirror : filter_linear, repeat_disable;
uniform float mirrored = 0.0;

// The home team's own paint (data/rink_look.gd). White in the pattern is the second colour.
uniform sampler2D pattern : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pattern_size = 3.0;
uniform int where = 0;
uniform vec3 paint_one : source_color = vec3(1.0);
uniform vec3 paint_two : source_color = vec3(1.0);
uniform float strength = 0.0;
uniform vec3 ring_colour : source_color = vec3(1.0);
uniform vec3 ring_pattern : source_color = vec3(1.0);
uniform vec3 board_colour : source_color = vec3(0.80, 0.81, 0.82);
uniform vec3 kick_colour : source_color = vec3(0.80, 0.52, 0.015);

const vec3 ICE = vec3(0.84, 0.87, 0.88);
const vec3 RED = vec3(0.56, 0.010, 0.025);
const vec3 BLUE = vec3(0.015, 0.075, 0.42);
const vec3 CREASE = vec3(0.20, 0.52, 0.80);

varying vec2 spot;

void vertex() {
	spot = VERTEX.xz;
}

float fill(float d) {
	float w = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(-w, w, d);
}

float line(float d, float width) {
	return fill(abs(d) - width * 0.5);
}

// A straight mark from a to b.
float dash(vec2 p, vec2 a, vec2 b, float width) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return fill(length(p - a - ab * t) - width * 0.5);
}

float boards(vec2 p) {
	vec2 q = abs(p) - (half_size - corner);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
}

// How much of the team's paint lies here. The order is RinkLook.Paint.
float team_paint(vec2 p) {
	vec2 a = abs(p);
	float from = length(p);
	float middle = fill(a.y - blue_z);
	if (where == 0) {
		return middle;
	} else if (where == 1) {
		return fill(abs(a.y - blue_z * 0.55) - 1.5);
	} else if (where == 2) {
		return middle * fill((abs(fract(atan(p.y, p.x) / 6.28319 * 12.0) - 0.5) - 0.25) * from * 0.52);
	} else if (where == 3) {
		return fill(half_size.x - 3.2 - a.x);
	} else if (where == 4) {
		return fill(goal_z - a.y);
	} else if (where == 5) {
		return middle * fill((abs(fract((p.x + p.y) / 7.0) - 0.5) - 0.25) * 4.9);
	} else if (where == 6) {
		return middle * fill((abs(fract((from - circle_r) / 3.4 - 0.25) - 0.5) - 0.25) * 3.4);
	}
	return middle * fill(p.x * sign(p.y));
}

void fragment() {
	vec2 a = abs(spot);
	float edge = boards(spot);
	if (edge > 0.0) {
		discard;
	}
	vec3 worn = texture(wear, spot / 14.0).rgb;
	vec3 worn2 = texture(wear, spot.yx / 23.0 + 0.37).rgb;
	// Clean ice at the start of a period, then the marks of play on top.
	vec2 cut = texture(marks, spot / (half_size * 2.0) + 0.5).rg;
	float scratch = max(max(worn.r, worn2.r * 0.7) * 0.45, cut.r);
	float snow = clamp((worn.g * 0.6 + worn2.g * 0.4) * 0.6 + cut.g * 0.9, 0.0, 1.0);

	// ---- paint, under the ice ----
	vec3 paint = ICE;
	float painted = 0.0;
	float drawn = texture(pattern, spot / pattern_size).r;
	paint = mix(paint, mix(paint_one, paint_two, drawn), team_paint(spot) * strength);

	// Crease: straight sides, then an arc.
	float out_z = goal_z - a.y;
	float crease = max(max(a.x - 1.22, length(vec2(a.x, out_z)) - crease_r), -out_z);
	paint = mix(paint, CREASE, fill(crease) * 0.85);
	painted = max(painted, line(crease, 0.05) * step(-0.03, out_z));
	// Inner corners of the crease.
	painted = max(painted, dash(vec2(a.x, out_z), vec2(1.22, 1.22), vec2(1.09, 1.22), 0.05));

	painted = max(painted, line(a.y - goal_z, 0.075));
	// Trapezoid behind the net.
	float behind = a.y - goal_z;
	painted = max(painted, dash(vec2(a.x, behind), vec2(3.35, 0.0), vec2(4.27, half_size.y - goal_z), 0.05));

	// End circles with their hash marks and the brackets round the dot.
	vec2 e = vec2(a.x - dot_x, a.y - end_dot_z);
	vec2 f = abs(e);
	painted = max(painted, line(length(e) - circle_r, 0.075));
	painted = max(painted, dash(f, vec2(circle_r - 0.02, 0.85), vec2(circle_r + 0.60, 0.85), 0.05));
	painted = max(painted, dash(f, vec2(0.38, 0.55), vec2(1.28, 0.55), 0.05));
	painted = max(painted, dash(f, vec2(0.38, 0.55), vec2(0.38, 1.45), 0.05));
	float spot_d = min(length(e), length(vec2(a.x - dot_x, a.y - neutral_dot_z)));
	float dot_side = min(abs(e.x) + step(0.5, length(e)), abs(a.x - dot_x) + step(0.5, spot_d));
	painted = max(painted, fill(spot_d - 0.305) - fill(spot_d - 0.27) * (1.0 - fill(dot_side - 0.20)));
	paint = mix(paint, RED, clamp(painted, 0.0, 1.0));

	paint = mix(paint, BLUE, line(a.y - blue_z, 0.3));
	float broken = smoothstep(-0.05, 0.05, abs(fract(spot.x / 0.6) - 0.5) - 0.10);
	paint = mix(paint, RED, line(spot.y, 0.3) * mix(1.0, broken, line(spot.y, 0.12)));
	float centre = length(spot);
	float round_it = fill(abs(centre - (circle_r + 3.72) * 0.5) - (circle_r - 3.72) * 0.5);
	float turned = texture(pattern, vec2(atan(spot.y, spot.x) / 6.28319 * 24.0, (centre - 3.72) / (circle_r - 3.72)) * 1.0).r;
	paint = mix(paint, mix(ring_colour, ring_pattern, turned), round_it * 0.80);
	vec4 crest = texture(centre_crest, spot / 7.4 + 0.5);
	paint = mix(paint, crest.rgb, crest.a * 0.92 * step(centre, 3.7));
	paint = mix(paint, BLUE, line(centre - circle_r, 0.075));
	// Made-up sponsors painted between the blue lines, four in one picture.
	vec2 ad = (spot - vec2(sign(spot.x) * 8.85, sign(spot.y) * 3.1)) / vec2(5.4, 1.8);
	if (abs(ad.x) < 0.5 && abs(ad.y) < 0.5) {
		vec2 corner_of = vec2(step(0.0, spot.x), step(0.0, spot.y));
		vec4 logo = texture(ice_ads, (ad + 0.5 + corner_of) * 0.5);
		paint = mix(paint, logo.rgb, logo.a * 0.85);
	}
	// Referee's half circle at the scorer's table.
	paint = mix(paint, RED, line(length(spot - vec2(half_size.x, 0.0)) - 3.05, 0.05));

	// ---- the surface ----
	// Paint sits under milky ice, so it is never quite solid, and snow covers it.
	paint = mix(paint, ICE, 0.05 + 0.14 * snow);
	paint *= 0.95 + 0.08 * worn2.b;
	// A cut has a dark side and a bright side, which is what makes it show on white ice.
	paint *= 1.0 - 0.30 * texture(marks, (spot + vec2(0.03, 0.03)) / (half_size * 2.0) + 0.5).r;
	paint = mix(paint, vec3(0.97, 0.99, 1.0), clamp(scratch * 0.55 + snow * snow * 0.16, 0.0, 1.0));
	// Grime and shade along the boards.
	paint *= mix(0.62, 1.0, smoothstep(0.0, 0.9, -edge)) * mix(0.93, 1.0, smoothstep(0.5, 4.0, -edge));
	ALBEDO = paint;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;

	// ---- mirror ----
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	vec2 tilt = (vec2(worn.b, worn2.b) - 0.5) * 0.012 + (vec2(worn2.g, worn.g) - 0.5) * 0.012;
	vec3 up = normalize(vec3(tilt.x, 1.0, tilt.y));
	vec3 r = reflect(eye, up);
	r.y = max(r.y, 0.02);
	float grazing = pow(1.0 - clamp(dot(-eye, up), 0.0, 1.0), 4.0);
	float shine = 0.035 + 0.55 * grazing;
	vec2 hit = world.xz + r.xz * (LAMP_HEIGHT / r.y);
	float clean = 1.0 - 0.45 * snow - 0.3 * scratch;
	vec3 glow = vec3(1.0, 0.985, 0.95) * lamps(vec2(hit.x, mix(hit.y, world.z - 4.0, 0.12)), min(mix(4.2, 2.6, mirrored) + 9.0 * grazing, 7.0)) * (8.0 + 26.0 * scratch) * shine * clean;

	// Step along the ice to the boards and see what is mirrored there.
	vec2 way = normalize(r.xz);
	float far = 0.0;
	for (int i = 0; i < 7; i++) {
		far += max(-boards(world.xz + way * far), 0.0);
	}
	float height = far * r.y / max(length(r.xz), 0.001);
	float soft = 0.03 + far * 0.10;
	vec3 wall = mix(kick_colour * 0.8, board_colour * 0.8, smoothstep(0.2 - soft, 0.2 + soft, height));
	wall *= 1.0 - smoothstep(board_height - soft, board_height + soft, height);
	glow += wall * (0.06 + 0.7 * grazing) * clean * exp(-far * 0.5) * (1.0 - mirrored);

	// The men, the nets and the real boards. Ice is a rough mirror, which smears
	// what is in it up and down the picture, and more so the higher it stands.
	if (mirrored > 0.5) {
		vec2 there = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + tilt * vec2(0.35, 0.6);
		float size = 1.0 / max(length(VERTEX), 4.0);
		vec4 seen = vec4(0.0);
		float sum = 0.0;
		for (int i = -3; i <= 3; i++) {
			float k = float(i);
			float w = exp(-k * k * 0.18);
			seen += w * texture(mirror, there + vec2(0.020 * sin(k * 2.4), 0.050 * k) * size);
			sum += w;
		}
		seen /= sum;
		// More than real ice does from straight above, or nobody would see it from there.
		float much = seen.a * (0.30 + 0.50 * grazing) * clean;
		ALBEDO = paint * (1.0 - much);
		glow = glow * (1.0 - 0.8 * seen.a) + seen.rgb * much / max(seen.a, 0.001);
	}
	EMISSION = glow;
}
