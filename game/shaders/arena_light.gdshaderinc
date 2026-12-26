// The lamps over the ice, shared by everything that reflects them.
const float LAMP_HEIGHT = 21.0;

// One bank: a row of three tall lamps. They are not all as bright.
float bank(vec2 at, vec2 id, vec2 cell, float blur) {
	id.x = clamp(id.x, -2.0, 1.0);
	vec2 q = at - (id + 0.5) * cell;
	float luck = fract(sin(dot(id, vec2(12.99, 78.23))) * 43758.5);
	q.y += (luck - 0.5) * 3.0;
	vec2 d = abs(q - vec2(clamp(floor(q.x / 1.25 + 0.5), -1.0, 1.0) * 1.25, 0.0)) - vec2(0.30, 1.05);
	float edge = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	return mix(0.35, 1.0, step(0.35, luck)) * (1.0 - smoothstep(-blur * 0.5, blur, edge));
}

// How bright the ceiling is where a mirrored ray meets it. Four rows of banks
// hang down the rink. A wide blur reaches past its own bank, so the nearest
// four are added up. Blur may be up to 7.
float lamps(vec2 at, float blur) {
	vec2 cell = vec2(9.5, 13.0);
	vec2 near = floor(at / cell - 0.5);
	float sum = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 id = near + vec2(float(i & 1), float(i >> 1));
		if (id.x >= -2.0 && id.x <= 1.0) {
			sum += bank(at, id, cell, blur);
		}
	}
	return min(sum, 1.4);
}
