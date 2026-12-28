shader_type spatial;
render_mode cull_disabled;
// Cloth that hangs from the roof: the team's pattern in two colours, a hem and the crest.
// UV = 0 to 1 across and down. COLOR.r is which one it is, 0 to 1.
uniform vec3 one : source_color;
uniform vec3 two : source_color;
uniform sampler2D pattern : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crest : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float tall = 2.0;

void vertex() {
	VERTEX.z += sin(TIME * 0.7 + COLOR.r * 40.0 + UV.y * 3.0) * 0.05 * UV.y;
}

void fragment() {
	bool swapped = fract(COLOR.r * 7.99) > 0.5;
	vec3 ground = swapped ? two : one;
	vec3 mark = swapped ? one : two;
	vec2 q = FRONT_FACING ? UV : vec2(1.0 - UV.x, UV.y);
	vec3 c = mix(ground, mark, 0.55 * texture(pattern, q * vec2(1.5, 1.5 * tall)).r);
	c = mix(c, mark, step(q.y, 0.05));
	vec2 badge = (q - vec2(0.5, 0.36)) * vec2(1.0, tall);
	c = mix(c, ground, 1.0 - smoothstep(0.42, 0.43, length(badge)));
	vec4 logo = texture(crest, badge / 0.74 + 0.5);
	c = mix(c, logo.rgb, logo.a * step(max(abs(badge.x), abs(badge.y)), 0.37));
	ALBEDO = c;
	EMISSION = c * 0.10;
	ROUGHNESS = 0.9;
}
