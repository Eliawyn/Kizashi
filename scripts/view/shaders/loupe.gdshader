shader_type canvas_item;
uniform vec4 rim : source_color = vec4(0.09, 0.18, 0.2, 1.0);
uniform vec4 paper : source_color = vec4(0.965, 0.937, 0.859, 1.0);

void fragment() {
	float d = distance(UV, vec2(0.5));
	vec4 c = vec4(texture(TEXTURE, UV).rgb, 1.0);
	c = mix(c, paper, smoothstep(0.462, 0.468, d));
	c = mix(c, rim, smoothstep(0.476, 0.482, d));
	c.a = 1.0 - smoothstep(0.492, 0.5, d);
	COLOR = c;
}
