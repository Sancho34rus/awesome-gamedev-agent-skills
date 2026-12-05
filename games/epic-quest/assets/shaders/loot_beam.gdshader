// Vertical rarity beam over dropped items.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.6, 0.1, 1.0);
uniform float intensity = 1.0;

void fragment() {
	float h = UV.y;
	float edge = pow(sin(UV.x * 3.14159), 2.0);
	float fade = pow(h, 1.6) * (0.75 + 0.25 * sin(TIME * 4.0 + (1.0 - h) * 8.0));
	ALBEDO = beam_color.rgb * intensity * 1.5;
	ALPHA = clamp(fade * edge * beam_color.a * intensity, 0.0, 1.0);
}
