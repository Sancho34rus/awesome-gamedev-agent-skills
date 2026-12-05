shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;
// Billboard health bar drawn in one quad. Per-instance values keep a single shared material.

instance uniform float ratio = 1.0;
instance uniform float chip = 1.0;           // delayed "recent damage" segment
instance uniform vec4 fill_color : source_color = vec4(0.85, 0.15, 0.12, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV;
	float border = step(uv.x, 0.015) + step(0.985, uv.x) + step(uv.y, 0.12) + step(0.88, uv.y);
	vec3 bg = vec3(0.06, 0.05, 0.05);
	vec3 col = bg;
	if (uv.x < chip) col = vec3(1.0, 0.85, 0.55);
	if (uv.x < ratio) col = fill_color.rgb * (1.15 - uv.y * 0.45);
	col = mix(col, vec3(0.0), clamp(border, 0.0, 1.0) * 0.9);
	ALBEDO = col;
	ALPHA = 0.95;
}
