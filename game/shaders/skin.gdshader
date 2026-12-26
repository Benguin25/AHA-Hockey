shader_type spatial;
render_mode diffuse_burley;
// A man's head. The picture is wrapped round it like a label round a can, from
// bind-pose coordinates: UV = (x, y), UV2.x = z. COLOR.r marks the eyeballs and
// alpha is baked shading. See tools/models/faces.py.

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

const float AXIS_Z = -0.045;
const float TOP = 1.90;
const float LOW = 1.54;

void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	float round_him = atan(p.x, -(p.z - AXIS_Z)) / TAU;
	vec2 at = vec2(0.5 + round_him, (TOP - p.y) / (TOP - LOW));
	// The angle jumps at the back of the head. Its steepness must not.
	float other = fract(round_him + 1.0);
	float dx = abs(dFdx(round_him)) < abs(dFdx(other)) ? dFdx(round_him) : dFdx(other);
	float dy = abs(dFdy(round_him)) < abs(dFdy(other)) ? dFdy(round_him) : dFdy(other);
	vec3 c = textureGrad(face, at, vec2(dx, dFdx(at.y)), vec2(dy, dFdy(at.y))).rgb;
	float eye = step(0.5, COLOR.r);
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	// Black neck guard, so nothing bare shows where the collar opens.
	float w = fwidth(p.y) + 0.0005;
	float guard = 1.0 - smoothstep(-w, w, p.y - 0.42 * p.z - 1.634);
	c = mix(c, vec3(0.018, 0.019, 0.023), guard);
	ALBEDO = c * mix(0.45, 1.0, COLOR.a);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.5;
	// Nose and forehead shine a little, hair and beard do not.
	float shiny = smoothstep(-0.12, -0.15, p.z) * smoothstep(0.05, 0.25, light);
	ROUGHNESS = mix(mix(0.62, 0.44, shiny), 0.06, eye);
	ROUGHNESS = mix(ROUGHNESS, 0.85, guard);
	SPECULAR = mix(0.38, 0.6, eye);
	SSS_STRENGTH = 0.10 * (1.0 - eye) * (1.0 - guard) * smoothstep(0.04, 0.15, light);
	// Light bleeding through and round, so the dark side is warm and never flat.
	BACKLIGHT = vec3(0.07, 0.028, 0.018) * (1.0 - eye) * (1.0 - guard);
}
