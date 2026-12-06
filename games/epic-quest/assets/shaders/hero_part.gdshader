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
uniform int rank = 1;              // gear rank I-X: engraved, glowing runes, embers, sparks, filigree, flowing runes, nebula, heat aura, prism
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
	if (realism > 0.0) {
		float n_fine = vnoise(obj_pos * 90.0);
		float n_mid = vnoise(obj_pos * 22.0);
		if (m.r > 0.5) {
			// skin: soft blotches, warm subsurface and a gentle sheen
			c *= mix(1.0, 0.94 + 0.1 * n_mid, realism);
			BACKLIGHT = c * vec3(0.9, 0.35, 0.25) * 0.25 * realism;
			rough = mix(rough, 0.55, realism);
			bump_h = n_fine * 0.4;
			bump_k = 0.004;
		} else if (m.g > 0.5) {
			// hair: strand streaks and an anisotropic-looking highlight band
			float strands = vnoise(vec3(obj_pos.x * 140.0, obj_pos.y * 8.0, obj_pos.z * 140.0));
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
			float brushed = vnoise(vec3(obj_pos.x * 6.0, obj_pos.y * 160.0, obj_pos.z * 6.0));
			float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			c *= mix(1.0, (0.85 + 0.25 * brushed) * (1.0 + edge * 0.35), realism);
			rough = mix(rough, 0.22 + 0.25 * n_mid, realism);
			bump_h = brushed * 0.5 + n_mid * 0.5;
			bump_k = 0.005;
		} else {
			// cloth & leather: woven fibre bump, slight colour fibres, matte
			float weave = sin(obj_pos.x * 260.0 + n_fine * 2.0) * sin(obj_pos.y * 260.0 + n_fine * 2.0) * 0.5 + 0.5;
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
	// gear rank finish on armour and weapons (never on skin, hair or eyes)
	vec3 rank_emit = vec3(0.0);
	if (rank >= 2 && m.r < 0.5 && m.g < 0.5 && m.b < 0.5) {
		float rk = min(float(rank - 1), 5.0);    // 1..5 (VII-X add their own layers below)
		float field = vnoise(obj_pos * 9.0) * 0.6 + vnoise(obj_pos * 19.0) * 0.4;
		float iso = abs(fract(field * 7.0) - 0.5);
		float gate = smoothstep(0.42, 0.58, vnoise(obj_pos * 5.0 + vec3(3.1)));
		float lines = (1.0 - smoothstep(0.0, 0.06, iso)) * gate;
		// II: engraved grooves; III+: the grooves glow and pulse
		c *= 1.0 - lines * 0.35;
		float pulse = 0.7 + 0.3 * sin(TIME * 2.2 + field * 9.0);
		if (rank >= 3) {
			rank_emit += rank_color.rgb * lines * (0.35 + 0.35 * (rk - 2.0)) * pulse;
		}
		// IV+: ember veins in the crevices
		if (rank >= 4) {
			float vein = 1.0 - smoothstep(0.0, 0.08, abs(vnoise(obj_pos * 14.0) - 0.5));
			rank_emit += rank_color.rgb * vein * (1.0 - baked_ao) * 0.9;
		}
		// V+: twinkling star sparks
		if (rank >= 5) {
			vec3 cell = floor(obj_pos * 70.0);
			float star = step(0.985, hash3(cell)) * (0.5 + 0.5 * sin(TIME * 4.0 + hash3(cell + 7.0) * 40.0));
			rank_emit += mix(rank_color.rgb, vec3(1.0), 0.6) * star * 2.0;
		}
		// VI: polished gold filigree and a slow divine sheen (VII+: filigree in the rank metal)
		if (rank >= 6) {
			vec3 fil = rank == 6 ? vec3(1.0, 0.78, 0.32) : mix(rank_color.rgb, vec3(1.0), 0.35);
			c = mix(c, fil * (0.8 + 0.3 * field), lines * 0.8);
			metal = max(metal, lines);
			float sweep = pow(0.5 + 0.5 * sin(rel_h * 3.0 - TIME * 1.5), 12.0);
			rank_emit += rank_color.rgb * sweep * 0.25;
		}
		// VII+: energy flows along the runes
		if (rank >= 7) {
			float flow = pow(0.5 + 0.5 * sin(field * 30.0 - TIME * 3.0), 6.0);
			rank_emit += rank_color.rgb * lines * flow * 1.2;
		}
		// VIII+: a slow astral nebula drifts over the metal
		if (rank >= 8) {
			float neb = vnoise(obj_pos * 3.0 + vec3(0.0, TIME * 0.15, 0.0));
			rank_emit += rank_color.rgb * smoothstep(0.55, 0.9, neb) * 0.35;
		}
		// IX+: a flickering heat aura on the silhouette
		if (rank >= 9) {
			float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			rank_emit += rank_color.rgb * edge * (0.6 + 0.4 * sin(TIME * 5.0 + field * 6.0)) * 0.8;
		}
		// X: the runes shimmer through every colour
		if (rank >= 10) {
			vec3 prism = 0.5 + 0.5 * cos(6.2831 * (field * 2.0 + TIME * 0.25 + vec3(0.0, 0.33, 0.67)));
			rank_emit += prism * lines * 1.4;
		}
		rough = mix(rough, rough * 0.7, min(rk * 0.2, 1.0));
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
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
		float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
		EMISSION += glow_color.rgb * glow_strength * (rim * pulse + 0.08);
	}
}
