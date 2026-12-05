// Modular hero parts: palette-safe recolouring of skin / hair / eyes through a mask,
// colourised armour variants and rarity / upgrade glow.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_black, filter_nearest;
uniform bool use_mask = false;
uniform vec3 skin_color : source_color = vec3(0.965, 0.753, 0.612);
uniform vec3 hair_color : source_color = vec3(0.42, 0.23, 0.12);
uniform float hair_ref_lum = 0.1;
uniform vec3 eye_color : source_color = vec3(0.17, 0.48, 0.84);
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_strength = 0.0;
uniform float metallic_amount = 0.0;
uniform float roughness_amount = 0.75;
uniform vec4 glow_color : source_color = vec4(1.0, 0.6, 0.1, 1.0);
uniform float glow_strength = 0.0;

const vec3 SKIN_REF = vec3(0.92, 0.53, 0.34); // KayKit skin tone in linear space

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 m = use_mask ? texture(mask_tex, UV).rgb : vec3(0.0);
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float metal = 0.0;
	if (m.r > 0.5) {
		c = c * (skin_color / SKIN_REF);
	} else if (m.g > 0.5) {
		c = hair_color * clamp(lum / max(hair_ref_lum, 0.01), 0.35, 1.9);
	} else if (m.b > 0.5) {
		c = eye_color;
	} else {
		if (tint_strength > 0.0) {
			vec3 colourised = tint.rgb * clamp(lum * 2.4, 0.0, 1.6);
			c = mix(c, colourised, tint_strength);
		}
		metal = metallic_amount * smoothstep(0.08, 0.35, lum);
	}
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = mix(roughness_amount, 0.35, metal);
	if (glow_strength > 0.0) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
		float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
		EMISSION = glow_color.rgb * glow_strength * (rim * pulse + 0.08);
	}
}
