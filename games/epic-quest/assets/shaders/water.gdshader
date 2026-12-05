// Lake / river / marsh water: layered moving normals, depth-based colour and
// clarity, soft shore foam, screen-space refraction, fresnel and sun glints.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.04, 0.24, 0.40, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.22, 0.62, 0.66, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float wave_height = 0.08;
uniform float clarity = 1.6;        // metres until the bottom fades into deep colour
uniform float refraction = 0.035;
uniform float foam_width = 0.45;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.2 + wpos.x * 0.4) * wave_height + cos(TIME * 0.9 + wpos.z * 0.5) * wave_height;
}

float wave_h(vec2 p) {
	float a = texture(noise_tex, p * 0.045 + vec2(TIME * 0.021, TIME * 0.013)).r;
	float b = texture(noise_tex, p * 0.11 - vec2(TIME * 0.017, -TIME * 0.026)).r;
	float c = texture(noise_tex, p * 0.31 + vec2(-TIME * 0.04, TIME * 0.033)).r;
	return a * 0.5 + b * 0.32 + c * 0.18;
}

void fragment() {
	// surface normal from the height field (world space -> view space)
	float e = 0.35;
	float h0 = wave_h(wpos.xz);
	float hx = wave_h(wpos.xz + vec2(e, 0.0));
	float hz = wave_h(wpos.xz + vec2(0.0, e));
	vec3 wn = normalize(vec3((h0 - hx) * 2.2, 1.0, (h0 - hz) * 2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// depth of the water column behind this pixel
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vpos.xyz /= vpos.w;
	float depth = max(VERTEX.z - vpos.z, 0.0);

	// refracted bottom, only where something is actually behind the surface
	vec2 off = wn.xz * refraction * clamp(depth, 0.0, 1.0);
	vec2 ruv = SCREEN_UV + off;
	float raw2 = texture(depth_tex, ruv).r;
	vec4 vpos2 = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, raw2, 1.0);
	vpos2.xyz /= vpos2.w;
	if (VERTEX.z - vpos2.z < 0.0) {
		ruv = SCREEN_UV;
	}
	vec3 behind = texture(screen_tex, ruv).rgb;

	float murk = clamp(depth / clarity, 0.0, 1.0);
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 1.0, murk));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float transmit = (1.0 - murk) * 0.75 * (1.0 - fres);

	// foam where the water touches the shore and around objects
	float fn = texture(noise_tex, wpos.xz * 0.6 + vec2(TIME * 0.05, 0.0)).r;
	float foam = (1.0 - smoothstep(0.0, foam_width, depth)) * smoothstep(0.35, 0.65, fn + (1.0 - depth / foam_width) * 0.4);
	float glint = smoothstep(0.86, 0.9, h0 + fn * 0.12) * 0.5;

	ALBEDO = mix(water * (1.0 - transmit), foam_color.rgb, foam) + vec3(glint);
	EMISSION = behind * shallow_color.rgb * transmit * (1.0 - foam) * 0.9;
	ALPHA = clamp(smoothstep(0.0, 0.12, depth) + foam * 0.2, 0.0, 1.0);
	ROUGHNESS = mix(0.04, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
