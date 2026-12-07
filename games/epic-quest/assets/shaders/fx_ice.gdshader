// Glassy ice crystal: dark transmissive body, bright fresnel rim and inner glow,
// sharp specular. `fade` dissolves it (shatter / melt).
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_always, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.62, 0.9, 1.0, 1.0);
uniform float glow = 1.4;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.2);
	ALBEDO = tint.rgb * 0.28;
	EMISSION = tint.rgb * (0.18 + rim * glow);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ALPHA = clamp((0.5 + rim * 0.5) * fade, 0.0, 1.0);
}
