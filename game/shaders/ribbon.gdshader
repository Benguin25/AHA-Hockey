shader_type spatial;
render_mode unshaded, cull_disabled;
// LED ribbon board. UV = (metres along, 0 bottom to 1 top).
uniform sampler2D message : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brightness = 1.5;

void fragment() {
	vec3 c = texture(message, vec2(UV.x / 26.0 + TIME * 0.02, 1.0 - UV.y)).rgb;
	float w = fwidth(UV.y) * 24.0;
	float dots = mix(0.72 + 0.28 * sin(UV.y * 24.0 * TAU), 0.86, clamp(w, 0.0, 1.0));
	ALBEDO = c * dots * brightness;
}
