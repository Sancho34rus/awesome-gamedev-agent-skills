// Soft cinematic vignette drawn under the HUD (update 1.7): darkens and
// slightly cools the frame edges so the eye stays on the hero.
shader_type canvas_item;

uniform float strength = 0.32;
uniform vec3 edge_tint : source_color = vec3(0.12, 0.1, 0.2);

void fragment() {
	vec2 q = UV - vec2(0.5);
	q.x *= 1.35;
	float v = smoothstep(0.38, 0.85, length(q));
	COLOR = vec4(edge_tint, v * strength);
}
