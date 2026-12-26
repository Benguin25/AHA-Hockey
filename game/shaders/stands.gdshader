shader_type spatial;
// Concrete steps and walls. COLOR is the paint.
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 grime = texture(wear, place.xz * 0.21 + place.y * 0.13).gb;
	float back = clamp((place.y - 0.5) / 9.0, 0.0, 1.0);
	ALBEDO = COLOR.rgb * (0.72 + 0.30 * grime.x + 0.12 * grime.y) * mix(1.0, 0.42, back);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
