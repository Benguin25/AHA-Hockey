// The lamps over the ice, shared by everything that reflects them.
const float LAMP_HEIGHT = 21.0;

// How bright the ceiling is where a mirrored ray meets it. Banks of lamps hang
// in four rows down the rink, not all of them the same.
float lamps(vec2 at, float blur) {
	vec2 cell = vec2(9.5, 13.0);
	vec2 id = vec2(clamp(floor(at.x / cell.x), -2.0, 1.0), floor(at.y / cell.y));
	vec2 q = at - (id + 0.5) * cell;
	float luck = fract(sin(dot(id, vec2(12.99, 78.23))) * 43758.5);
	q.y += (luck - 0.5) * 3.0;
	// Each bank is a row of three tall lamps.
	vec2 d = abs(q - vec2(clamp(floor(q.x / 1.25 + 0.5), -1.0, 1.0) * 1.25, 0.0)) - vec2(0.30, 1.05);
	float edge = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	float strength = mix(0.35, 1.0, step(0.35, luck));
	return strength * (1.0 - smoothstep(-blur * 0.5, blur, edge)) + 0.10 * exp(-dot(q, q) / 9.0);
}
