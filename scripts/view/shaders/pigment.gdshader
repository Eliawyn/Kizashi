shader_type canvas_item;
// Pigment irrégulier et grain, appliqués à toutes les formes peintes.
uniform float pigment = 0.22;
uniform float grain = 0.08;
uniform float cell = 14.0;
varying vec2 at;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX + 512.0;
}

void fragment() {
	float n = noise(at / cell) * 0.55 + noise(at / (cell * 0.41) + 9.0) * 0.3 + noise(at / (cell * 0.13)) * 0.15;
	float g = hash(floor(at * 2.3)) - 0.5;
	COLOR.rgb *= 1.0 + (n - 0.5) * 2.0 * pigment + g * grain;
}
