// Round portrait with a soft edge and a faint arcane rim light.
shader_type canvas_item;

uniform vec4 rim : source_color = vec4(0.45, 0.6, 1.0, 0.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec4 c = texture(TEXTURE, UV);
	float edge = smoothstep(1.0, 0.95, d);
	c.rgb = mix(c.rgb, rim.rgb, smoothstep(0.78, 1.0, d) * rim.a);
	COLOR = vec4(c.rgb, c.a * edge) * COLOR;
}
