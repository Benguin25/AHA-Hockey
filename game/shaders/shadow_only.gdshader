shader_type spatial;
render_mode shadow_to_opacity, specular_disabled;
// See-through ice for the men on the menus: only their shadows show.

void fragment() {
	ALBEDO = vec3(0.0);
}
