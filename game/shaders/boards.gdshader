shader_type spatial;
render_mode cull_front;
// The boards, seen from the ice: kick plate, white plastic, made-up ads, the
// painted lines carried up from the ice, panel joints and puck marks.
// UV = (metres along the wall, metres up). Drawn from the inside only, so the
// near ones never hide the play.
uniform float top = 1.07;
uniform float goal_z;
uniform float blue_z;
uniform float ad_length = 4.6;
uniform float around;
uniform sampler2D ads : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
// What the skates have thrown at it this period. R: how thick.
uniform sampler2D snow : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float snow_height = 2.4;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float line(float d, float width) {
	float w = max(fwidth(d), 0.0001);
	return 1.0 - smoothstep(-w, w, abs(d) - width * 0.5);
}

void fragment() {
	float up = UV.y;
	vec3 white = vec3(0.80, 0.81, 0.82);
	vec3 c = white;
	float count = floor(around / ad_length);
	float place = UV.x / around * count;
	vec2 ad = vec2(place / 8.0, 1.0 - (up - 0.225) / 0.80);
	if (up > 0.225 && up < 1.025) {
		c = texture(ads, ad).rgb * 0.84;
	}
	vec3 smudge = texture(wear, vec2(UV.x, up) * vec2(0.09, 0.31)).rgb;
	// Black rubber streaks where pucks have hit.
	c = mix(c, vec3(0.10), 0.35 * smoothstep(0.35, 0.8, smudge.r) * smoothstep(1.0, 0.3, up));
	c *= 0.93 + 0.09 * smudge.g;
	c = mix(c, vec3(0.60, 0.02, 0.04), line(abs(at.z) - goal_z, 0.055) + line(at.z, 0.3));
	c = mix(c, vec3(0.02, 0.09, 0.45), line(abs(at.z) - blue_z, 0.3));
	// Joints between panels.
	c *= 1.0 - 0.45 * line(fract(UV.x / 2.44) * 2.44 - 1.22, 0.012);
	vec3 kick = vec3(0.80, 0.52, 0.015) * (0.80 + 0.25 * smudge.g);
	float w = fwidth(up);
	c = mix(kick, c, smoothstep(0.2 - w, 0.2 + w, up));
	c *= 1.0 - 0.5 * line(up - 0.2, 0.012);
	// Darker into the corner with the ice.
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.16, up));
	// The boards are white too, so snow on them shows by the shade under each lump.
	vec2 there = vec2(UV.x / around, up / snow_height);
	float thick = texture(snow, there).r;
	float above = texture(snow, there + vec2(0.0, 0.028 / snow_height)).r;
	c = mix(c, vec3(0.93, 0.96, 1.0) * (1.0 - 0.35 * clamp(above - thick, 0.0, 1.0)), smoothstep(0.05, 0.45, thick) * 0.92);
	c *= 1.0 - 0.30 * clamp(above - thick, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.34, 0.9, thick);
	SPECULAR = 0.45;
}
