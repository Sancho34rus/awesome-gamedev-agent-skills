// Expanding ground ring / telegraph circle drawn on a quad.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float progress = 0.0;      // 0..1 animation time
uniform float thickness = 0.12;
uniform bool filled = false;       // telegraph: filled disc that grows

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a;
	if (filled) {
		float inner = smoothstep(progress, progress - 0.02, d) * 0.35;
		float border = smoothstep(0.02, 0.0, abs(d - 0.97)) ;
		a = (inner + border) * step(d, 1.0);
	} else {
		float r = progress;
		a = smoothstep(thickness, 0.0, abs(d - r)) * (1.0 - progress);
	}
	ALBEDO = color.rgb * 1.6;
	ALPHA = clamp(a * color.a, 0.0, 1.0);
}
