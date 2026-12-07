// Animated flame shell for fireballs, meteors and explosions: 3D value-noise fbm
// scrolling upwards, coloured from embers to white-hot by heat = fresnel + noise.
// `dissolve` burns the shell away (explosions), `intensity` is HDR (feeds glow).
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 hot : source_color = vec4(1.0, 0.92, 0.6, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.45, 0.08, 1.0);
uniform vec4 cool : source_color = vec4(0.45, 0.05, 0.02, 1.0);
uniform float intensity = 2.4;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float speed = 1.8;
uniform float scale = 1.7;
uniform float seed = 0.0;

varying vec3 lpos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0.0, 0.0, 0.0)), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
				   mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
				   mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 3; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec3 p = normalize(lpos) * scale + vec3(seed);
	float n = fbm(p + vec3(0.0, -TIME * speed, TIME * 0.3));
	float fres = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = fres * 0.85 + n * 0.75 - dissolve * 1.25 - 0.1;
	vec3 col = mix(cool.rgb, mid.rgb, smoothstep(0.1, 0.5, heat));
	col = mix(col, hot.rgb, smoothstep(0.5, 0.95, heat));
	ALBEDO = col * intensity;
	ALPHA = clamp(smoothstep(0.02, 0.3, heat), 0.0, 1.0);
}
