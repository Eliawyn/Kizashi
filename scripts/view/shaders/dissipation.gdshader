shader_type canvas_item;
render_mode blend_premul_alpha;
// Sprite précalculé (alpha prémultiplié) : teinte d'impact et dissipation en encre.
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float ghost : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ghost_color : source_color = vec4(0.06, 0.5, 0.47, 1.0);
uniform vec4 ink : source_color = vec4(0.09, 0.18, 0.2, 1.0);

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

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float n = noise(UV * 11.0) * 0.65 + noise(UV * 31.0) * 0.35;
	float keep = smoothstep(dissolve * 1.15 - 0.12, dissolve * 1.15, n + 0.02);
	c.rgb = mix(c.rgb, ink.rgb * c.a, clamp(dissolve * 2.2, 0.0, 1.0));
	c.rgb = mix(c.rgb, vec3(1.0, 0.93, 0.8) * c.a, flash);
	c.rgb = mix(c.rgb, ghost_color.rgb * c.a * (0.55 + 0.6 * dot(c.rgb, vec3(0.33))), ghost);
	COLOR = c * mix(1.0, keep, step(0.001, dissolve)) * opacity;
}
