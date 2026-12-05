// Additive overlay used for hit flashes, elite auras, stealth shimmer and freeze.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, depth_test_disabled;

uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float rim = 0.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0);
	vec3 col = flash_color.rgb * flash + rim_color.rgb * rim * fres * pulse;
	ALBEDO = col;
	ALPHA = clamp(max(flash, rim * fres), 0.0, 1.0);
}
