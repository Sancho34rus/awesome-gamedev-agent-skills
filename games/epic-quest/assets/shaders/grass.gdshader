// Dense grass tufts (MultiMesh). Each instance is a clump of crossed blades.
// Root-to-tip colour gradient in the region's grass colours, per-clump hue
// variation (instance colour), layered wind with travelling gusts, blades
// bending away from the hero, sun translucency and a smooth shrink-out with
// distance instead of popping.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx, depth_prepass_alpha;

uniform vec3 root_col : source_color = vec3(0.16, 0.36, 0.1);
uniform vec3 tip_col : source_color = vec3(0.56, 0.78, 0.3);
uniform vec3 dry_col : source_color = vec3(0.7, 0.66, 0.36);
uniform float wind_strength = 1.0;
uniform float wind_speed = 1.4;
uniform vec3 player_pos = vec3(0.0, -1000.0, 0.0);
uniform float push_radius = 1.4;
uniform float fade_start = 22.0;
uniform float fade_end = 34.0;
uniform float translucency = 0.55;

varying float blade_h;
varying float dryness;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / 0.7, 0.0, 1.0);   // 0 at the root, 1 at the tip
	blade_h = h;
	dryness = INSTANCE_CUSTOM.r;
	// smooth shrink-out with camera distance
	float d = distance(origin, CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(fade_start, fade_end, d);
	VERTEX *= fade;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wind_speed;
	float gust = 0.55 + 0.45 * sin(t * 0.6 - wp.x * 0.09 - wp.z * 0.05);
	float sway = (sin(t * 1.7 + wp.x * 0.6 + wp.z * 0.45) * 0.6 + sin(t * 3.1 + wp.z * 1.3) * 0.25) * gust;
	vec3 bend = vec3(sway, 0.0, sway * 0.55) * 0.16 * wind_strength;
	// the hero parts the grass
	vec2 away = wp.xz - player_pos.xz;
	float pd = length(away);
	float push = (1.0 - smoothstep(0.2, push_radius, pd)) * step(abs(wp.y - player_pos.y), 2.0);
	bend.xz += normalize(away + vec2(0.001)) * push * 0.45;
	bend.y -= push * 0.25;
	// world-space offset converted to model space, weighted to the tip
	vec3 local_bend = (inverse(mat3(MODEL_MATRIX)) * bend) * h * h;
	VERTEX += local_bend;
}

void fragment() {
	vec3 c = mix(root_col * 0.55, tip_col, blade_h);
	c = mix(c, dry_col, dryness * blade_h);
	c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	BACKLIGHT = c * translucency * blade_h;
	// soft fake AO at the root so the tufts sit in the ground
	AO = mix(0.45, 1.0, blade_h);
	AO_LIGHT_AFFECT = 0.6;
}
