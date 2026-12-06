// Monsters: one shader for every creature surface. The low-poly source models
// only carry a flat colour per surface, so the look is built here from the
// surface's material kind (chosen in ModelLibrary.creature_material):
//   0 skin   - mottled hide, pores, warm subsurface (orcs, mushroom king)
//   1 fur    - strands, darker tips, lighter belly, soft sheen (wolves)
//   2 scales - cell pattern with dark grooves, glossy plates, pale belly (dragons)
//   3 slime  - wet gloss, inner glow, drifting bubbles, translucent rim (blobs)
//   4 metal  - brushed steel with worn edges     5 gold - polished, warm
//   6 wood   - grain rings                      7 leather - fine grain
//   8 horn / bone - growth rings and cracks      9 eye - glassy, optional glow
//  10 hair   - strands with a highlight band    11 wet flesh (mouth, tongue)
//  12 textured cloth / armour (bandits)        13 textured bone (skeletons)
// Every kind also gets the baked vertex AO, a ground-to-top value gradient,
// a rim light and a bump from the procedural height.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform int kind = 0;
uniform vec4 base_color : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform vec4 accent_color : source_color = vec4(0.9, 0.85, 0.7, 1.0); // belly / tips / inner glow
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform vec4 tex_tint : source_color = vec4(1.0);
uniform float tex_tint_strength = 0.0;
uniform float detail = 1.0;          // 0 = flat (graphics "low"), 1 = full detail
instance uniform float pattern_scale = 1.0; // set per mesh: 2.2 / mesh size, so patterns match the figure
uniform float ao_amount = 0.9;
uniform float rim_amount = 0.3;
uniform vec4 glow_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform float glow_strength = 0.0;   // eyes of bosses / elites, slime cores

varying vec3 obj_pos;
varying vec3 obj_nrm;
varying float baked_ao;
varying float rel_h;

void vertex() {
	obj_pos = VERTEX * pattern_scale;
	obj_nrm = NORMAL;
	baked_ao = COLOR.r;
	rel_h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm(vec3 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13) * 0.28 + vnoise(p * 4.37) * 0.17;
}

// x = distance to the nearest cell centre, y = distance to the cell border
vec2 voronoi(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = hash33(i + g) * 0.8 + 0.1;
				float d = length(g + o - f);
				if (d < d1) {
					d2 = d1;
					d1 = d;
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return vec2(d1, d2 - d1);
}

// 1 while a pattern of frequency `freq` spans several pixels, 0 once it
// would alias into single-pixel speckles.
float aa(float px, float freq) {
	return 1.0 - smoothstep(0.18, 0.5, px * freq);
}

void fragment() {
	float px = length(fwidth(obj_pos));
	vec3 c = base_color.rgb;
	if (use_tex) {
		vec3 t = texture(albedo_tex, UV).rgb;
		c = mix(t, t * tex_tint.rgb * 1.6, tex_tint_strength);
	}
	float rough = 0.7;
	float metal = 0.0;
	float spec = 0.5;
	float h = 0.0;        // procedural height for the bump
	float bump_k = 0.0;
	vec3 emit = vec3(0.0);
	vec3 back = vec3(0.0);
	float belly = smoothstep(0.1, -0.7, obj_nrm.y); // faces pointing down
	float k = detail;

	if (kind == 0) {
		float m = fbm(obj_pos * 7.0);
		float pores = vnoise(obj_pos * 70.0);
		c *= mix(1.0, 0.82 + 0.34 * m, k);
		c = mix(c, c * vec3(1.08, 0.95, 0.85), k * smoothstep(0.55, 0.8, vnoise(obj_pos * 3.0)) * 0.6);
		rough = 0.62;
		back = c * vec3(0.8, 0.3, 0.2) * 0.3;
		h = m * 0.6 + pores * 0.4;
		bump_k = 0.012;
	} else if (kind == 1) {
		vec3 sp = vec3(obj_pos.x * 95.0, obj_pos.y * 18.0, obj_pos.z * 95.0);
		float strands = vnoise(sp) * 0.6 + vnoise(sp * 2.1) * 0.4;
		float clump = fbm(obj_pos * 9.0);
		float tips = smoothstep(0.55, 0.95, strands);
		c *= mix(1.0, 0.7 + 0.45 * strands, k);
		c = mix(c, accent_color.rgb, k * tips * 0.25);
		c = mix(c, c * 1.25 + accent_color.rgb * 0.08, k * belly * 0.6);
		c *= mix(1.0, 0.85 + 0.25 * clump, k);
		rough = 0.88;
		spec = 0.3;
		float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		c += accent_color.rgb * sheen * 0.12 * k;
		back = c * 0.25;
		h = strands * 0.7 + clump * 0.3;
		bump_k = 0.02;
	} else if (kind == 2) {
		vec2 v = k > 0.0 ? voronoi(obj_pos * 26.0) : vec2(0.5);
		float groove = 1.0 - smoothstep(0.02, 0.12, v.y);
		float dome = 1.0 - smoothstep(0.0, 0.6, v.x);
		float hue = vnoise(obj_pos * 4.0);
		c *= mix(1.0, (0.8 + 0.35 * dome) * (1.0 - groove * 0.55), k);
		c = mix(c, c * vec3(1.12, 1.02, 0.85), k * hue * 0.5);
		// pale ridged belly plates
		float plates = smoothstep(0.35, 0.5, abs(fract(obj_pos.y * 9.0) - 0.5));
		c = mix(c, mix(accent_color.rgb, accent_color.rgb * 0.7, plates), k * belly * 0.75);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		c += vec3(0.25, 0.12, 0.35) * fres * 0.35 * k; // faint iridescence at grazing angles
		rough = mix(0.62, 0.32, dome * k);
		spec = 0.6;
		h = dome * (1.0 - groove);
		bump_k = 0.02;
	} else if (kind == 3) {
		float t = TIME * 0.35;
		float swirl = fbm(obj_pos * 5.0 + vec3(0.0, t, t * 0.6));
		vec2 bub = k > 0.0 ? voronoi(obj_pos * 14.0 + vec3(0.0, -TIME * 0.25, 0.0)) : vec2(1.0);
		float bubble = 1.0 - smoothstep(0.08, 0.16, bub.x);
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		vec3 core = mix(c, accent_color.rgb, 0.4);
		c = mix(c * 0.55, c * 1.15, mix(1.0, facing, k));
		c *= mix(1.0, 0.85 + 0.3 * swirl, k);
		emit = core * (pow(facing, 3.0) * 0.18 + bubble * 0.25) * k + glow_color.rgb * glow_strength * pow(facing, 2.0) * 0.5;
		rough = mix(0.5, 0.07, k);
		spec = 0.85;
		back = c * 0.8;
		h = swirl * 0.3 + bubble * 0.7;
		bump_k = 0.01;
	} else if (kind == 4 || kind == 5) {
		float brushed = mix(0.5, vnoise(vec3(obj_pos.x * 4.0, obj_pos.y * 120.0, obj_pos.z * 4.0)), aa(px, 120.0));
		float wear = smoothstep(0.62, 0.8, fbm(obj_pos * 12.0));
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		if (kind == 5) {
			c = mix(c, vec3(1.0, 0.76, 0.3), 0.4);
		}
		c *= mix(1.0, (0.82 + 0.3 * brushed) * (1.0 + edge * 0.4) * (1.0 - wear * 0.35), k);
		metal = kind == 5 ? 1.0 : 0.85;
		rough = (kind == 5 ? 0.22 : 0.34) + wear * 0.3 * k;
		h = brushed * 0.5 + wear * 0.5;
		bump_k = 0.006;
	} else if (kind == 6) {
		float rings = mix(0.5, sin((length(obj_pos.xz) * 90.0 + fbm(obj_pos * 6.0) * 6.0)) * 0.5 + 0.5, aa(px, 90.0));
		float grain = vnoise(vec3(obj_pos.x * 40.0, obj_pos.y * 4.0, obj_pos.z * 40.0));
		c *= mix(1.0, 0.75 + 0.2 * rings + 0.15 * grain, k);
		rough = 0.8;
		h = rings * 0.6 + grain * 0.4;
		bump_k = 0.01;
	} else if (kind == 7) {
		float g = mix(0.5, fbm(obj_pos * 40.0), aa(px, 40.0));
		c *= mix(1.0, 0.82 + 0.3 * g, k);
		rough = 0.68;
		spec = 0.4;
		h = g;
		bump_k = 0.008;
	} else if (kind == 8 || kind == 13) {
		float growth = mix(0.5, sin(obj_pos.y * 120.0 + fbm(obj_pos * 8.0) * 3.0) * 0.5 + 0.5, aa(px, 120.0));
		float crack = k > 0.0 ? 1.0 - smoothstep(0.0, 0.05, voronoi(obj_pos * 9.0).y) : 0.0;
		float age = fbm(obj_pos * 5.0);
		vec3 ivory = c * mix(vec3(1.08, 1.04, 0.92), vec3(0.8, 0.72, 0.6), age);
		c = mix(c, ivory, k);
		if (kind == 8) {
			c *= mix(1.0, 0.9 + 0.12 * growth, k);
		}
		c *= mix(1.0, 1.0 - crack * 0.45, k);
		rough = 0.55;
		h = growth * 0.4 + (1.0 - crack) * 0.6;
		bump_k = 0.01;
	} else if (kind == 9) {
		rough = 0.04;
		spec = 1.0;
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		c *= 0.9 + 0.2 * facing;
		emit = glow_color.rgb * glow_strength * (0.6 + 0.4 * facing);
	} else if (kind == 10) {
		float strands = mix(0.5, vnoise(vec3(obj_pos.x * 120.0, obj_pos.y * 10.0, obj_pos.z * 120.0)), aa(px, 120.0));
		c *= mix(1.0, 0.75 + 0.45 * strands, k);
		float band = pow(clamp(1.0 - abs(dot(NORMAL, VIEW) - 0.55) * 3.0, 0.0, 1.0), 3.0);
		c += c * band * 0.5 * k;
		rough = 0.45;
		h = strands;
		bump_k = 0.012;
	} else if (kind == 11) {
		float m = fbm(obj_pos * 18.0);
		c *= mix(1.0, 0.85 + 0.3 * m, k);
		rough = 0.18;
		spec = 0.8;
		back = c * 0.5;
		h = m;
		bump_k = 0.006;
	} else if (kind == 12) {
		float weave = mix(0.5, sin(obj_pos.x * 300.0) * sin(obj_pos.y * 300.0) * 0.5 + 0.5, aa(px, 300.0));
		float dirt = fbm(obj_pos * 6.0);
		c *= mix(1.0, (0.9 + 0.08 * weave) * (0.85 + 0.25 * dirt), k);
		rough = 0.8;
		h = weave * 0.5 + dirt * 0.5;
		bump_k = 0.004;
	}

	// painted-miniature grading: darker toward the ground, cooler in occlusion
	c *= mix(1.0, mix(0.72, 1.05, smoothstep(0.0, 1.6, rel_h)), k);
	float occ = mix(1.0, baked_ao, ao_amount);
	c *= mix(vec3(1.0), mix(vec3(0.55, 0.58, 0.72), vec3(1.0), occ), 0.6);

	if (bump_k > 0.0 && k > 0.0) {
		float hb = h * bump_k * k;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(hb) * r1 + dFdy(hb) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}

	ALBEDO = clamp(c, 0.0, 1.0);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = occ;
	AO_LIGHT_AFFECT = 0.3;
	RIM = rim_amount;
	RIM_TINT = 0.55;
	BACKLIGHT = back * k;
	EMISSION = emit;
}
