// Stylised foliage: alpha-scissor leaves with layered wind, per-plant colour
// variation, darker inner/lower leaves (fake AO) and sun translucency.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut = 0.35;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.3;
uniform float ao_amount = 0.55;
uniform float height_scale = 1.0;
uniform float hue_variation = 0.12;
uniform float translucency = 0.4;

varying float plant_rand;
varying float leaf_h;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	plant_rand = fract(sin(dot(floor(origin.xz * 0.5), vec2(12.9898, 78.233))) * 43758.5453);
	float h = max(VERTEX.y, 0.0) * height_scale;
	leaf_h = h;
	float t = TIME * wind_speed;
	float gust = 0.6 + 0.4 * sin(t * 0.23 + wp.x * 0.02 + wp.z * 0.015);
	float sway = (sin(t + wp.x * 0.35 + wp.z * 0.27) + 0.4 * sin(t * 2.3 + wp.z * 0.9)) * wind_strength * h * 0.08 * gust;
	float flutter = sin(t * 7.0 + wp.x * 3.1 + wp.y * 2.7) * wind_strength * 0.012 * min(h, 3.0);
	VERTEX.x += sway + flutter;
	VERTEX.z += sway * 0.6 - flutter * 0.5;
	VERTEX.y += flutter * 0.4;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float ao = mix(1.0, COLOR.r, ao_amount);
	vec3 c = tex.rgb * tint.rgb * ao;
	// warmer / cooler, lighter / darker plants so forests don't look cloned
	c *= mix(vec3(1.0), vec3(1.0 + hue_variation, 1.0 + hue_variation * 0.4, 1.0 - hue_variation), plant_rand - 0.3);
	c *= 0.86 + 0.24 * plant_rand;
	c *= mix(0.72, 1.0, clamp(leaf_h * 0.35 + 0.4, 0.0, 1.0));
	ALBEDO = c;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	BACKLIGHT = c * translucency;
}
