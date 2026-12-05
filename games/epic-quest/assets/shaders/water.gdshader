// Stylised lake water: gentle waves, fresnel sky tint and moving sparkles.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.05, 0.32, 0.50, 0.88);
uniform vec4 shallow_color : source_color = vec4(0.25, 0.70, 0.75, 0.75);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float wave_height = 0.08;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.2 + wpos.x * 0.4) * wave_height + cos(TIME * 0.9 + wpos.z * 0.5) * wave_height;
}

void fragment() {
	vec2 uv1 = wpos.xz * 0.04 + vec2(TIME * 0.02, TIME * 0.013);
	vec2 uv2 = wpos.xz * 0.07 - vec2(TIME * 0.017, -TIME * 0.021);
	float n = texture(noise_tex, uv1).r * 0.5 + texture(noise_tex, uv2).r * 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec4 col = mix(shallow_color, deep_color, smoothstep(0.35, 0.65, n));
	float sparkle = smoothstep(0.78, 0.84, n) * 0.6;
	ALBEDO = col.rgb + vec3(sparkle) + fres * vec3(0.25, 0.35, 0.45);
	ALPHA = clamp(col.a + fres * 0.2, 0.0, 1.0);
	ROUGHNESS = 0.08;
	METALLIC = 0.1;
	NORMAL_MAP = normalize(vec3(n - 0.5, n - 0.5, 1.0)) * 0.5 + 0.5;
}
