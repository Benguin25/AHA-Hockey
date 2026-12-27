shader_type canvas_item;
// The rink far behind two men standing close: nearer, darker and out of focus.
// One half fades into the other in the middle of the screen.

uniform float zoom = 1.55;
uniform float soft = 0.0045;
uniform vec3 dim = vec3(0.62, 0.74, 0.95);
uniform bool left = false;

void fragment() {
	vec2 at = (UV - 0.5) / zoom + 0.5;
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int i = 0; i < 32; i++) {
		float far = sqrt((float(i) + 0.5) / 32.0);
		float turn = float(i) * 2.39996;
		vec2 off = vec2(cos(turn), sin(turn) * 1.78) * far * soft;
		sum += texture(TEXTURE, at + off).rgb;
		all += 1.0;
	}
	COLOR.rgb = sum / all * dim;
	COLOR.a = left ? 1.0 - smoothstep(0.42, 0.58, SCREEN_UV.x) : 1.0;
}
