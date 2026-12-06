// Rarity light pillar over dropped items: a thin quad that always turns to
// the camera around the vertical axis, so from the top-down view it reads as
// a narrow ray of light instead of a coloured ring.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.6, 0.1, 1.0);
uniform float intensity = 1.0;

void vertex() {
	vec3 up = normalize(MODEL_MATRIX[1].xyz) * length(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz)) * length(MODEL_MATRIX[0].xyz);
	vec3 fwd = normalize(cross(side, up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float h = 1.0 - UV.y;   // 0 at the ground, 1 at the top
	float core = exp(-pow((UV.x - 0.5) * 7.0, 2.0));
	float glow = exp(-pow((UV.x - 0.5) * 3.2, 2.0)) * 0.35;
	float fade = pow(1.0 - h, 1.4) * (0.8 + 0.2 * sin(TIME * 4.0 - h * 9.0));
	float base = smoothstep(0.0, 0.06, h);
	// kept below the bloom threshold: many pillars side by side add up to a
	// soft glow instead of a white-out
	ALBEDO = min(mix(beam_color.rgb, vec3(1.0), core * 0.3) * intensity, vec3(0.95));
	ALPHA = clamp((core * 0.8 + glow * 0.6) * fade * base * beam_color.a * intensity * 0.75, 0.0, 0.8);
}
