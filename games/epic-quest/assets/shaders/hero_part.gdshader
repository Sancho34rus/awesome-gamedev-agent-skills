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

uniform float realism = 1.0;       // 0 = flat toon colours, 1 = material shading below
uniform float rim_amount = 0.22;
uniform int rank = 1;              // gear rank I-X: engraved, glowing runes, crevice glow, rim light, filigree, flowing runes, astral haze, breathing rim, colour-shifting runes
uniform vec4 rank_color : source_color = vec4(0.4, 0.85, 1.0, 1.0);
uniform float ao_amount = 0.85;    // baked vertex-colour occlusion (see tools/import/ao_baker.gd)

const vec3 SKIN_REF = vec3(0.92, 0.53, 0.34); // KayKit skin tone in linear space

varying vec3 obj_pos;
varying float rel_h;
varying float baked_ao;

void vertex() {
	obj_pos = VERTEX;
	baked_ao = COLOR.r;
	rel_h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

// 1 while a pattern of frequency `freq` is several pixels wide, 0 once it
// would alias into single-pixel speckles.
float aa(float px, float freq) {
	return 1.0 - smoothstep(0.18, 0.5, px * freq);
}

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
	float rough = mix(roughness_amount, 0.35, metal);
	float bump_h = 0.0;
	float bump_k = 0.0;
	// object-space size of one screen pixel: fine noise fades to its average
	// before it gets smaller than a pixel, so the figure never "boils" into
	// blocky pixel speckles at game-camera distance
	float px = length(fwidth(obj_pos));
	if (realism > 0.0) {
		float n_fine = mix(0.5, vnoise(obj_pos * 90.0), aa(px, 90.0));
		float n_mid = mix(0.5, vnoise(obj_pos * 22.0), aa(px, 22.0));
		if (m.r > 0.5) {
			// skin: soft blotches, warm subsurface and a gentle sheen
			c *= mix(1.0, 0.94 + 0.1 * n_mid, realism);
			BACKLIGHT = c * vec3(0.9, 0.35, 0.25) * 0.25 * realism;
			rough = mix(rough, 0.55, realism);
			bump_h = n_fine * 0.4;
			bump_k = 0.004;
		} else if (m.g > 0.5) {
			// hair: strand streaks and an anisotropic-looking highlight band
			float strands = mix(0.5, vnoise(vec3(obj_pos.x * 140.0, obj_pos.y * 8.0, obj_pos.z * 140.0)), aa(px, 140.0));
			c *= mix(1.0, 0.8 + 0.4 * strands, realism);
			rough = mix(rough, 0.42, realism);
			float band = pow(clamp(1.0 - abs(dot(NORMAL, VIEW) - 0.55) * 3.0, 0.0, 1.0), 3.0);
			c += hair_color * band * 0.35 * realism;
			bump_h = strands;
			bump_k = 0.006;
		} else if (m.b > 0.5) {
			rough = 0.1;
			SPECULAR = 0.9;
		} else if (metal > 0.05) {
			// armour: brushed streaks, darker crevices and bright worn edges
			float brushed = mix(0.5, vnoise(vec3(obj_pos.x * 6.0, obj_pos.y * 160.0, obj_pos.z * 6.0)), aa(px, 160.0));
			float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			c *= mix(1.0, (0.85 + 0.25 * brushed) * (1.0 + edge * 0.35), realism);
			rough = mix(rough, 0.22 + 0.25 * n_mid, realism);
			bump_h = brushed * 0.5 + n_mid * 0.5;
			bump_k = 0.005;
		} else {
			// cloth & leather: woven fibre bump, slight colour fibres, matte
			float weave = mix(0.5, sin(obj_pos.x * 260.0 + n_fine * 2.0) * sin(obj_pos.y * 260.0 + n_fine * 2.0) * 0.5 + 0.5, aa(px, 260.0));
			c *= mix(1.0, 0.9 + 0.12 * n_mid + 0.06 * weave, realism);
			rough = mix(rough, 0.86, realism * 0.6);
			bump_h = weave * 0.5 + n_fine * 0.5;
			bump_k = 0.003;
		}
		// darker feet, lighter head: grounds the figure like a painted model
		c *= mix(1.0, mix(0.78, 1.06, smoothstep(0.0, 1.7, rel_h)), realism);
		float hb = bump_h * bump_k * realism;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(hb) * r1 + dFdy(hb) * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	// gear rank finish on armour and weapons (never on skin, hair or eyes).
	// Calm and readable: the item keeps its own colours; the rank shows as
	// thin smooth rune lines, a soft rim in the rank colour and, from rank VI,
	// a slow light sweep. Emission stays low so it never blooms into a blob.
	vec3 rank_emit = vec3(0.0);
	if (rank >= 2 && m.r < 0.5 && m.g < 0.5 && m.b < 0.5) {
		float rk = float(rank - 1);              // 1..9
		float field = vnoise(obj_pos * 4.0) * 0.65 + vnoise(obj_pos * 8.0) * 0.35;
		float f7 = field * 5.0;
		float iso = abs(fract(f7) - 0.5);
		float fw = max(fwidth(f7), 0.0001);
		// a few long rune bands instead of a crackle over the whole surface
		float gate = smoothstep(0.45, 0.6, vnoise(obj_pos * 2.5 + vec3(3.1)));
		float lines = (1.0 - smoothstep(0.035, 0.035 + fw * 1.5, iso)) * gate;
		lines *= 1.0 - smoothstep(0.12, 0.3, fw);   // too far to draw them crisply: drop them
		// II: engraved grooves
		c *= 1.0 - lines * 0.22;
		float pulse = 0.8 + 0.2 * sin(TIME * 1.6 + field * 6.0);
		vec3 rune_col = rank_color.rgb;
		// X: the runes slowly shift through every colour
		if (rank >= 10) {
			rune_col = mix(rune_col, 0.55 + 0.45 * cos(6.2831 * (field + TIME * 0.12 + vec3(0.0, 0.33, 0.67))), 0.7);
		}
		// III+: the grooves glow, a little brighter every rank
		if (rank >= 3) {
			rank_emit += rune_col * lines * (0.12 + 0.05 * rk) * pulse;
		}
		// IV+: a faint warm glow deep in the crevices
		if (rank >= 4) {
			rank_emit += rank_color.rgb * pow(1.0 - baked_ao, 2.0) * 0.18;
		}
		// V+: a soft rim of light in the rank colour
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		if (rank >= 5) {
			rank_emit += rank_color.rgb * fres * (0.1 + 0.035 * (rk - 4.0));
		}
		// VI+: polished filigree in the runes and a slow sweep of light
		if (rank >= 6) {
			vec3 fil = rank == 6 ? vec3(1.0, 0.8, 0.38) : mix(rank_color.rgb, vec3(1.0), 0.45);
			c = mix(c, fil * 0.85, lines * 0.6);
			metal = max(metal, lines * 0.8);
			float sweep = pow(0.5 + 0.5 * sin(rel_h * 2.4 - TIME * 1.2), 16.0);
			rank_emit += rank_color.rgb * sweep * 0.12;
		}
		// VII+: light travels along the runes
		if (rank >= 7) {
			float flow = pow(0.5 + 0.5 * sin(field * 18.0 - TIME * 2.2), 8.0);
			rank_emit += rune_col * lines * flow * 0.35;
		}
		// VIII+: a faint astral haze drifts over the metal
		if (rank >= 8) {
			float neb = vnoise(obj_pos * 2.0 + vec3(0.0, TIME * 0.12, 0.0));
			rank_emit += rank_color.rgb * smoothstep(0.6, 0.95, neb) * 0.08;
		}
		// IX+: the rim breathes like a heat aura
		if (rank >= 9) {
			rank_emit += rank_color.rgb * fres * (0.5 + 0.5 * sin(TIME * 2.5)) * 0.12;
		}
		rough = mix(rough, rough * 0.75, min(rk * 0.12, 1.0));
		rank_emit = min(rank_emit, vec3(0.9));
	}
	// baked occlusion: creases and seams darken albedo a little and ambient fully
	float occ = mix(1.0, baked_ao, ao_amount);
	c *= mix(1.0, occ, 0.55);
	AO = occ;
	AO_LIGHT_AFFECT = 0.25;
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	RIM = rim_amount * realism;
	RIM_TINT = 0.4;
	EMISSION = rank_emit;
	if (glow_strength > 0.0) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float pulse = 0.8 + 0.2 * sin(TIME * 2.0);
		EMISSION += glow_color.rgb * glow_strength * rim * pulse;
	}
}
