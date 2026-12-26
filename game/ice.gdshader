shader_type spatial;
render_mode cull_disabled;

// Draws the ice and its markings from the rink dimensions.
uniform vec2 half_size;
uniform float corner;
uniform float goal_z;
uniform float blue_z;
uniform float net_half;
uniform float circle_r;
uniform float dot_x;
uniform float end_dot_z;
uniform float neutral_dot_z;
uniform float crease_r;

const vec3 ICE = vec3(0.74, 0.79, 0.83);
const vec3 RED = vec3(0.78, 0.09, 0.13);
const vec3 BLUE = vec3(0.07, 0.24, 0.68);
const vec3 CREASE = vec3(0.45, 0.70, 0.92);

varying vec2 spot;

void vertex() {
	spot = VERTEX.xz;
}

// 1 inside, 0 outside, with a one-pixel soft edge.
float fill(float d) {
	float w = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(-w, w, d);
}

float line(float d, float width) {
	return fill(abs(d) - width * 0.5);
}

void fragment() {
	vec2 a = abs(spot);
	vec2 q = a - (half_size - corner);
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	if (edge > 0.0) {
		discard;
	}
	vec3 c = ICE;

	// Crease: half circle in front of each goal line.
	float crease = max(length(vec2(spot.x, a.y - goal_z)) - crease_r, a.y - goal_z);
	c = mix(c, CREASE, fill(crease));
	c = mix(c, RED, line(crease, 0.05));

	c = mix(c, RED, line(a.y - goal_z, 0.06));
	c = mix(c, BLUE, line(a.y - blue_z, 0.3));
	c = mix(c, RED, line(spot.y, 0.3) );

	// Centre circle and dot.
	c = mix(c, BLUE, line(length(spot) - circle_r, 0.06));
	c = mix(c, BLUE, fill(length(spot) - 0.2));

	// End circles and dots.
	float end_d = length(vec2(a.x - dot_x, a.y - end_dot_z));
	c = mix(c, RED, line(end_d - circle_r, 0.06));
	c = mix(c, RED, fill(end_d - 0.3));

	// Neutral zone dots.
	c = mix(c, RED, fill(length(vec2(a.x - dot_x, a.y - neutral_dot_z)) - 0.3));

	ALBEDO = c;
	ROUGHNESS = 0.28;
	SPECULAR = 0.4;
}
