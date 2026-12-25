shader_type canvas_item;
render_mode blend_premul_alpha;
// Ondulation légère d'une image déjà peinte ; la base reste fixe.
uniform float amount = 0.05;
uniform float speed = 6.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float free = 1.0 - UV.y;
	vec2 uv = UV + vec2(sin(TIME * speed + UV.y * 9.0) * amount * free * free, 0.0);
	COLOR = texture(TEXTURE, uv) * opacity;
}
