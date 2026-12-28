shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Rink glass: almost clear, with polished edges, joints, smears and lamp glints.
// UV = (metres along, metres up from the boards).
#include "res://game/shaders/arena_light.gdshaderinc"
uniform float height = 1.8;
uniform float bench_x;
uniform float bench_side = -1.0;
uniform float bench_z;
uniform float pane = 1.22;
// Which panes are broken, counted along the glass. -1 is none.
uniform float broken[8];
// The same snow as on the boards, higher up. It starts at the foot of the glass.
uniform sampler2D snow : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float snow_height = 2.4;
uniform float board_top = 1.07;
uniform float around = 160.0;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;

float line(float d, float width) {
	float w = max(fwidth(d), 0.0001);
	// Thin lines fade with distance instead of flickering.
	return (1.0 - smoothstep(-w, w, abs(d) - width * 0.5)) * min(1.0, width / w * 1.2);
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (world.x * bench_side > bench_x - 0.5 && abs(world.z) < bench_z && abs(world.z) > 0.6) {
		discard;
	}
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (dot(n, eye) > 0.0) {
		n = -n;
	}
	float x = fract(UV.x / pane) * pane;
	float which = floor(UV.x / pane + 0.5);
	float cut = 0.0;
	for (int i = 0; i < 8; i++) {
		if (broken[i] >= 0.0 && abs(which - broken[i]) < 0.5) {
			// Teeth of glass still stand in the frame.
			float side = abs(x - pane * 0.5);
			float along = side < UV.y ? UV.y : UV.x;
			// Straight breaks between points at uneven depths.
			float spot = along * 9.0 + broken[i] * 3.7;
			float before = fract(sin(floor(spot) * 91.7) * 437.5);
			float after = fract(sin((floor(spot) + 1.0) * 91.7) * 437.5);
			float tooth = 0.015 + 0.17 * pow(mix(before, after, fract(spot)), 2.5);
			// Little is left standing up high.
			tooth *= mix(1.0, 0.35, smoothstep(0.3, height, UV.y));
			float gap = min(side, UV.y) - tooth;
			if (gap > 0.0) {
				discard;
			}
			cut = 0.35 + 0.65 * (1.0 - smoothstep(0.0, 0.015, -gap));
		}
	}
	float joint = line(x - pane * 0.5, 0.020);
	float rim = line(UV.y - height + 0.010, 0.022);
	float fresnel = 0.03 + 0.6 * pow(1.0 - abs(dot(eye, n)), 4.0);
	vec3 smear = texture(wear, vec2(UV.x * 0.11, UV.y * 0.23)).rgb;
	vec3 r = reflect(eye, n);
	float glint = 0.0;
	if (r.y > 0.02) {
		glint = lamps(world.xz + r.xz * ((LAMP_HEIGHT - world.y) / r.y), 0.8);
	}
	float haze = 0.035 + 0.05 * smear.g + 0.10 * smear.r + 0.10 * fresnel;
	ALBEDO = mix(vec3(0.72, 0.82, 0.86), vec3(0.86, 0.95, 0.96), max(rim, joint));
	ALPHA = clamp(haze + joint * 0.42 + rim * 0.65 + cut * 0.6, 0.0, 0.9);
	float thick = smoothstep(0.05, 0.6, texture(snow, vec2(UV.x / around, (UV.y + board_top) / snow_height)).r) * step(UV.y + board_top, snow_height);
	ALBEDO = mix(ALBEDO, vec3(0.93, 0.96, 1.0), thick);
	ALPHA = max(ALPHA, thick * 0.75);
	EMISSION = vec3(1.0, 0.98, 0.95) * glint * fresnel * 3.0;
	ROUGHNESS = 0.1;
	SPECULAR = 0.3;
}
