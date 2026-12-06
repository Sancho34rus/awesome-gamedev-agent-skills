// Adult hero parts (Quaternius base + outfits, see tools/art/build_heroes.py).
// One shader, several part modes:
//   0 outfit  - painted texture recoloured per mask channel with the class / item
//               palette (R primary cloth, G secondary cloth, B metal, A leather)
//   1 skin    - body skin from neutral luminance detail * skin tone
//   2 face    - skin + makeup (lips, lash line, blush, shadow) + face paint
//   3 hair    - luminance detail * hair colour with a soft sheen band
//   4 eyes    - iris recoloured through the texture alpha, optional glow
//   5 brows   - flat hair-coloured strips
//   6 ears    - untextured skin (elf ears)
//   7 cape    - untextured cloth in the primary colour with a metal trim
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform int part = 0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = true;
uniform bool use_orm = false;
uniform float normal_depth = 1.0;

// outfit palette: rgb colour, a = how strongly it replaces the painted colour
uniform vec4 col_primary : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 col_secondary : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 col_metal : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 col_leather : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 mask_refs = vec4(0.27, 0.1, 0.58, 0.26);   // median luminance per mask channel
uniform float metallic_amount = 0.75;

uniform vec3 skin_color : source_color = vec3(0.93, 0.72, 0.6);
uniform vec3 hair_color : source_color = vec3(0.42, 0.23, 0.12);
uniform vec3 eye_color : source_color = vec3(0.17, 0.48, 0.84);
uniform float eye_glow = 0.0;

uniform sampler2D makeup_tex : hint_default_black, filter_linear_mipmap;   // R lips, G lash line, B blush, A shadow
uniform sampler2D paint_tex : hint_default_black, filter_linear_mipmap;    // R stripes, G runes, B freckles
uniform vec4 lip_color : source_color = vec4(0.78, 0.32, 0.38, 0.0);
uniform float liner_strength = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.32, 0.18, 0.12, 0.0);
uniform float blush_strength = 0.0;
uniform vec4 paint_color : source_color = vec4(0.1, 0.1, 0.12, 0.0);
uniform int paint_mode = 0;     // 0 none, 1 war stripes, 2 runes, 3 freckles

uniform vec4 glow_color : source_color = vec4(1.0, 0.6, 0.1, 1.0);
uniform float glow_strength = 0.0;
uniform int rank = 1;
uniform vec4 rank_color : source_color = vec4(0.4, 0.85, 1.0, 1.0);
uniform float realism = 1.0;
uniform float rim_amount = 0.2;

varying vec3 obj_pos;
varying float rel_h;

void vertex() {
	obj_pos = VERTEX;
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

// textures are sampled as linear colour; the detail / luminance references
// were authored in sRGB, so compare in sRGB and turn the ratio back to linear
float to_srgb(float v) {
	return pow(max(v, 0.0), 1.0 / 2.2);
}

float lin(float v) {
	return pow(max(v, 0.0), 2.2);
}

vec3 recolour(vec3 c, float lum, vec4 pal, float m, float ref) {
	vec3 target = pal.rgb * lin(clamp(lum / max(ref, 0.02), 0.35, 1.75));
	return mix(c, target, clamp(m * pal.a, 0.0, 1.0));
}

void fragment() {
	vec3 c = vec3(1.0);
	float metal = 0.0;
	float rough = 0.6;
	float ao = 1.0;
	vec3 emit = vec3(0.0);
	float sss = 0.0;
	bool gear = false;
	if (part == 0) {
		gear = true;
		c = texture(albedo_tex, UV).rgb;
		vec4 m = texture(mask_tex, UV);
		float lum = to_srgb(dot(c, vec3(0.299, 0.587, 0.114)));
		c = recolour(c, lum, col_primary, m.r, mask_refs.x);
		c = recolour(c, lum, col_secondary, m.g, mask_refs.y);
		c = recolour(c, lum, col_leather, m.a, mask_refs.w);
		c = recolour(c, lum, col_metal, m.b, mask_refs.z);
		metal = m.b * metallic_amount;
		if (use_orm) {
			vec3 orm = texture(orm_tex, UV).rgb;
			ao = orm.r;
			rough = mix(orm.g, 0.3, m.b * 0.6);
			metal = max(metal, orm.b * 0.8);
		} else {
			rough = mix(0.78, 0.32, m.b);
		}
	} else if (part == 1 || part == 2 || part == 6) {
		vec3 st = part == 6 ? vec3(0.214) : texture(albedo_tex, UV).rgb;
		float dl = max(st.r, 0.002);
		float d = to_srgb(dl);
		vec3 tinted = st / dl;
		c = skin_color * lin(clamp(d * 2.0, 0.55, 1.35)) * mix(vec3(1.0), tinted, 0.5);
		rough = 0.55;
		sss = 1.0;
		if (part == 2) {
			vec4 mk = texture(makeup_tex, UV);
			c = mix(c, c * shadow_color.rgb * 2.2, mk.a * shadow_color.a);
			c = mix(c, vec3(0.04, 0.025, 0.03), mk.g * liner_strength);
			c = mix(c, c * vec3(1.18, 0.82, 0.84), mk.b * blush_strength);
			c = mix(c, lip_color.rgb * lin(0.55 + d * 0.9), mk.r * lip_color.a);
			rough = mix(rough, 0.32, mk.r * lip_color.a);
			if (paint_mode > 0) {
				vec3 pt = texture(paint_tex, UV).rgb;
				float pm = paint_mode == 1 ? pt.r : (paint_mode == 2 ? pt.g : pt.b);
				vec3 pc = paint_mode == 3 ? c * vec3(0.72, 0.5, 0.36) : paint_color.rgb;
				c = mix(c, pc, pm * (paint_mode == 3 ? 0.7 : 0.9));
				if (paint_mode == 2) {
					emit += paint_color.rgb * pm * paint_color.a * 0.6;
				}
			}
		}
	} else if (part == 3) {
		float d = to_srgb(texture(albedo_tex, UV).r);
		c = hair_color * lin(clamp(d * 1.35, 0.3, 1.45));
		float band = pow(clamp(1.0 - abs(dot(NORMAL, VIEW) - 0.55) * 3.0, 0.0, 1.0), 3.0);
		c += hair_color * band * 0.3 * realism;
		rough = 0.42;
	} else if (part == 4) {
		vec4 e = texture(albedo_tex, UV);
		c = mix(e.rgb, eye_color * lin(clamp(to_srgb(e.r) * 1.6, 0.5, 1.5)), e.a);
		emit = eye_color * e.a * eye_glow;
		rough = 0.08;
		SPECULAR = 0.9;
	} else if (part == 5) {
		// brows read darker than the hair so light hair keeps a visible frame
		c = mix(hair_color, vec3(0.035, 0.022, 0.018), 0.55) * 0.8;
		rough = 0.7;
	} else if (part == 7) {
		// cape: primary cloth, inner side darker, a metal-coloured trim at the hem
		gear = true;
		float weave = vnoise(obj_pos * 140.0) * 0.08 + vnoise(obj_pos * 18.0) * 0.12;
		c = col_primary.rgb * (0.9 + weave);
		float hem = 1.0 - UV.y;    // glTF flips v: 0 = collar, 1 = hem
		float trim = smoothstep(0.86, 0.9, hem) * (1.0 - smoothstep(0.96, 0.985, hem));
		c *= mix(1.0, 0.7, smoothstep(0.985, 1.0, hem));
		trim = max(trim, smoothstep(0.035, 0.0, min(UV.x, 1.0 - UV.x)) * 0.8);
		c = mix(c, col_metal.rgb, trim);
		metal = trim * metallic_amount * 0.8;
		rough = mix(0.82, 0.35, trim);
		c *= FRONT_FACING ? 1.0 : 0.55;
	}
	if (use_normal && (part <= 4) && part != 6 && realism > 0.0) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth * realism;
	}
	if (sss > 0.0) {
		BACKLIGHT = c * vec3(0.9, 0.35, 0.25) * 0.3 * realism;
	}
	// gear rank finish and rarity glow (outfit parts only)
	if (gear && rank >= 2) {
		float rk = float(rank - 1);
		float field = vnoise(obj_pos * 5.0) * 0.65 + vnoise(obj_pos * 10.0) * 0.35;
		float f7 = field * 5.0;
		float iso = abs(fract(f7) - 0.5);
		float fw = max(fwidth(f7), 0.0001);
		float gate = smoothstep(0.45, 0.6, vnoise(obj_pos * 3.0 + vec3(3.1)));
		float lines = (1.0 - smoothstep(0.035, 0.035 + fw * 1.5, iso)) * gate;
		lines *= 1.0 - smoothstep(0.12, 0.3, fw);
		lines *= max(texture(mask_tex, UV).b, texture(mask_tex, UV).a);   // runes only on metal and leather
		c *= 1.0 - lines * 0.22;
		vec3 rune_col = rank_color.rgb;
		if (rank >= 10) {
			rune_col = mix(rune_col, 0.55 + 0.45 * cos(6.2831 * (field + TIME * 0.12 + vec3(0.0, 0.33, 0.67))), 0.7);
		}
		float pulse = 0.8 + 0.2 * sin(TIME * 1.6 + field * 6.0);
		if (rank >= 3) {
			emit += rune_col * lines * (0.12 + 0.05 * rk) * pulse;
		}
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		if (rank >= 5) {
			emit += rank_color.rgb * fres * (0.08 + 0.03 * (rk - 4.0));
		}
		if (rank >= 6) {
			float sweep = pow(0.5 + 0.5 * sin(rel_h * 2.4 - TIME * 1.2), 16.0);
			emit += rank_color.rgb * sweep * 0.1;
			metal = max(metal, lines * 0.8);
		}
		if (rank >= 7) {
			float flow = pow(0.5 + 0.5 * sin(field * 18.0 - TIME * 2.2), 8.0);
			emit += rune_col * lines * flow * 0.3;
		}
		if (rank >= 9) {
			emit += rank_color.rgb * fres * (0.5 + 0.5 * sin(TIME * 2.5)) * 0.1;
		}
		emit = min(emit, vec3(0.9));
	}
	if (gear && glow_strength > 0.0) {
		float fres2 = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		emit += glow_color.rgb * glow_strength * (0.35 + fres2) * (0.85 + 0.15 * sin(TIME * 2.0));
	}
	// darker feet, lighter head: grounds the figure like a painted miniature
	c *= mix(1.0, mix(0.82, 1.04, smoothstep(0.0, 1.9, rel_h)), realism);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	AO = ao;
	AO_LIGHT_AFFECT = 0.2;
	EMISSION = emit;
	RIM = rim_amount * realism;
	RIM_TINT = 0.4;
}
