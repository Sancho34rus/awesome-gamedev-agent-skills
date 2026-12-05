// Soft dark spot under a character's feet: grounds heroes and monsters even
// when real shadows are off, and adds contact occlusion when they are on.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float strength = 0.55;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = (1.0 - smoothstep(0.15, 1.0, d));
	ALBEDO = vec3(0.0);
	ALPHA = a * a * strength;
}
