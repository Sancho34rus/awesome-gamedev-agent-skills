// Stylised foliage: alpha-scissor leaves with wind sway and soft back-lighting.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut = 0.35;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.3;
uniform float ao_amount = 0.55;
uniform float height_scale = 1.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0) * height_scale;
	float t = TIME * wind_speed;
	float sway = (sin(t + wp.x * 0.35 + wp.z * 0.27) + 0.4 * sin(t * 2.3 + wp.z * 0.9)) * wind_strength * h * 0.08;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float ao = mix(1.0, COLOR.r, ao_amount);
	ALBEDO = tex.rgb * tint.rgb * ao;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.9;
	BACKLIGHT = tint.rgb * 0.25;
}
