// Weapon swing arc. UV.x runs along the arc, UV.y across its width.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float progress = 0.0;

void fragment() {
	float head = progress * 1.3;
	float along = smoothstep(head - 0.6, head, UV.x) * smoothstep(head + 0.02, head - 0.05, UV.x);
	float across = pow(sin(UV.y * 3.14159), 1.5);
	ALBEDO = color.rgb * 2.0;
	ALPHA = clamp(along * across * color.a * (1.0 - progress * 0.6), 0.0, 1.0);
}
