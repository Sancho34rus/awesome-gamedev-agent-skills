// Soft additive glow used for projectiles, orbs and particles (vertex colour aware).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float power = 1.5;

void fragment() {
	float fres = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color.rgb * COLOR.rgb * 1.8;
	ALPHA = clamp(pow(fres, power) * color.a * COLOR.a, 0.0, 1.0);
}
