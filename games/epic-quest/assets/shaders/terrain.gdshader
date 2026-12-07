// Splat terrain: vertex colour weights (r = path, g = rock, b = sand, a = meadow flowers)
// blended with several octaves of procedural noise — no tiling textures needed.
// Adds macro colour patches, blade speckle, pebbles on roads, rock strata on
// slopes, sand ripples, wet shores and a derivative bump map (no tangents needed).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_a : source_color = vec3(0.30, 0.58, 0.18);
uniform vec3 grass_b : source_color = vec3(0.46, 0.70, 0.22);
uniform vec3 dry_col : source_color = vec3(0.62, 0.62, 0.30);
uniform vec3 path_col : source_color = vec3(0.62, 0.48, 0.30);
uniform vec3 rock_col : source_color = vec3(0.46, 0.45, 0.44);
uniform vec3 sand_col : source_color = vec3(0.84, 0.76, 0.52);
uniform vec3 flower_col : source_color = vec3(0.95, 0.85, 0.35);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.045;
uniform float bump_strength = 1.0;
uniform float water_level = -0.9;
uniform float cloud_shadow = 0.26;   // drifting cloud shadows (0 = off)
uniform float glitter = 0.0;         // sparkling grains on sand / snow / crystal
// tiling detail sets from tools/art/terrain_textures.py: albedo (sRGB, mean 0.5)
// and packed RG normal / B height / A cavity. Two rotated scales hide repetition.
uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_detail = 0.0;      // 0 = old procedural look (textures missing / low quality)
uniform float detail_scale = 0.32;   // tiles per metre
uniform float detail_normal = 0.9;

varying vec3 world_pos;
varying vec3 world_nrm;

const mat2 ROT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

// two scales of the same map, crossfaded by a low-frequency mask
vec4 tex2(sampler2D t, vec2 uv, float m) {
	vec4 a = texture(t, uv);
	vec4 b = texture(t, ROT * uv * 0.41 + vec2(0.37, 0.11));
	return mix(a, b, m);
}

// triplanar sample for cliffs (w = blend weights)
vec4 tri3(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float macro = texture(noise_tex, p * noise_scale * 0.17 + vec2(0.31, 0.77)).r;
	float n1 = texture(noise_tex, p * noise_scale).r;
	float n2 = texture(noise_tex, p * noise_scale * 6.0).r;
	float n3 = texture(noise_tex, p * noise_scale * 23.0).r;
	float n4 = texture(noise_tex, p * noise_scale * 67.0 + vec2(0.5, 0.2)).r;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 70.0, dist);
	float mid = 1.0 - smoothstep(60.0, 160.0, dist);
	vec2 duv = p * detail_scale;
	float dm = smoothstep(0.35, 0.65, macro);
	float ud = use_detail * mid;
	vec4 g_a = tex2(grass_alb, duv, dm);
	vec4 g_n = tex2(grass_nrm, duv * 1.6, dm);
	vec4 d_a = tex2(dirt_alb, duv * 0.8, dm);
	vec4 d_n = tex2(dirt_nrm, duv * 0.8, dm);
	vec4 s_a = tex2(sand_alb, duv * 0.6, dm);
	vec4 s_n = tex2(sand_nrm, duv * 0.6, dm);

	// --- grass: lush and dry patches, mottling and fine blade speckle
	vec3 grass = mix(grass_a, grass_b, smoothstep(0.3, 0.7, n1));
	grass = mix(grass, dry_col, smoothstep(0.58, 0.82, macro) * 0.4);
	grass = mix(grass, grass_a * 0.72, smoothstep(0.42, 0.18, macro) * 0.35);
	grass *= 0.82 + 0.3 * n2;
	grass *= mix(1.0, 0.86 + 0.28 * n4, near);
	float clover = smoothstep(0.72, 0.78, n3) * (1.0 - smoothstep(0.5, 0.7, macro));
	grass = mix(grass, grass_b * 1.18, clover * 0.35 * near);
	grass *= mix(vec3(1.0), g_a.rgb * 2.0, ud * 0.85);
	vec3 col = grass;
	float h = mix(n2 * 0.45 + n3 * 0.35 + n4 * 0.2, g_n.b, ud);
	vec2 dn = (g_n.rg * 2.0 - 1.0) * 0.6;
	float cav = g_n.a;
	float bump = 0.05;
	float rough = 0.94;

	// --- flowers
	float flowers = COLOR.a * smoothstep(0.8, 0.84, n3);
	col = mix(col, flower_col * (0.8 + 0.4 * n2), flowers * 0.75);

	// --- dirt roads: worn centre, pebbles and grass tufts breaking the edge
	float path_w = smoothstep(0.2, 0.75, COLOR.r + (n2 - 0.5) * 0.45 - smoothstep(0.7, 0.9, n4) * 0.25 * (1.0 - COLOR.r));
	float pebble = smoothstep(0.66, 0.74, n4) * smoothstep(0.3, 0.7, n3);
	vec3 dirt = path_col * (0.78 + 0.35 * n3);
	dirt = mix(dirt, path_col * 0.62, smoothstep(0.55, 0.85, COLOR.r) * (0.5 + 0.5 * n2) * 0.35);
	dirt = mix(dirt, vec3(0.62, 0.6, 0.56) * (0.8 + 0.3 * n2), pebble * 0.65 * (1.0 - ud));
	dirt *= mix(vec3(1.0), d_a.rgb * 2.0, ud);
	// height-aware edge: stones poke through the grass before the soil does
	path_w = clamp(path_w + (d_n.b - 0.5) * 0.6 * ud * path_w * (1.0 - path_w) * 4.0, 0.0, 1.0);
	col = mix(col, dirt, path_w);
	h = mix(h, mix(n3 * 0.4 + pebble * 0.6, d_n.b, ud), path_w);
	dn = mix(dn, d_n.rg * 2.0 - 1.0, path_w);
	cav = mix(cav, d_n.a, path_w);
	bump = mix(bump, 0.07, path_w);
	rough = mix(rough, 0.97, path_w);

	// --- sand: wind ripples
	float sand_w = smoothstep(0.2, 0.8, COLOR.b);
	float ripple = sin(dot(p, vec2(0.83, 0.55)) * 3.2 + n2 * 7.0) * 0.5 + 0.5;
	col = mix(col, sand_col * (0.9 + 0.12 * ripple + 0.1 * n3) * mix(vec3(1.0), s_a.rgb * 2.0, ud), sand_w);
	h = mix(h, mix(ripple * 0.6 + n4 * 0.4, s_n.b, ud), sand_w);
	dn = mix(dn, (s_n.rg * 2.0 - 1.0) * 0.7, sand_w);
	cav = mix(cav, s_n.a, sand_w);
	bump = mix(bump, 0.035, sand_w);

	// --- rock on steep slopes and rock zones: triplanar strata
	float slope = 1.0 - clamp(world_nrm.y, 0.0, 1.0);
	float rock_w = smoothstep(0.3, 0.8, clamp(COLOR.g + smoothstep(0.35, 0.6, slope) + (n2 - 0.5) * 0.3, 0.0, 1.0));
	vec3 an = abs(world_nrm);
	float tri = texture(noise_tex, world_pos.zy * 0.11).r * an.x + texture(noise_tex, world_pos.xy * 0.11).r * an.z + n1 * an.y;
	tri /= max(an.x + an.y + an.z, 0.001);
	float strata = sin(world_pos.y * 2.6 + tri * 6.0) * 0.5 + 0.5;
	vec3 rock = rock_col * (0.66 + 0.42 * tri) * (0.88 + 0.2 * strata);
	vec3 tw = pow(an, vec3(4.0));
	tw /= max(tw.x + tw.y + tw.z, 0.001);
	vec3 rp = world_pos * detail_scale * 0.55;
	vec4 r_a = tri3(rock_alb, rp, tw);
	vec4 r_n = tri3(rock_nrm, rp, tw);
	rock *= mix(vec3(1.0), r_a.rgb * 2.0, ud);
	rock = mix(rock, grass_a * 0.8, smoothstep(0.62, 0.8, n2) * clamp(world_nrm.y, 0.0, 1.0) * 0.55); // moss on top faces
	rock_w = clamp(rock_w + (r_n.b - 0.5) * 0.5 * ud * rock_w * (1.0 - rock_w) * 4.0, 0.0, 1.0);
	col = mix(col, rock, rock_w);
	h = mix(h, mix(strata * 0.5 + n3 * 0.5, r_n.b, ud), rock_w);
	dn = mix(dn, (r_n.rg * 2.0 - 1.0) * 1.2, rock_w);
	cav = mix(cav, r_n.a, rock_w);
	bump = mix(bump, 0.12, rock_w);
	rough = mix(rough, 0.82, rock_w);

	// --- wet shore band and mud just above the water line
	float wet = 1.0 - smoothstep(water_level + 0.05, water_level + 0.7, world_pos.y);
	col = mix(col, col * vec3(0.55, 0.5, 0.42), wet * 0.75);
	rough = mix(rough, 0.25, wet);

	// cavity darkening in the bump pits
	col *= mix(1.0, 0.82 + 0.3 * h, near * 0.8 * (1.0 - ud));
	col *= mix(1.0, 0.7 + 0.6 * cav, ud * 0.8);
	AO = mix(1.0, clamp(0.55 + 0.9 * cav, 0.0, 1.0), ud);
	AO_LIGHT_AFFECT = 0.4;

	// slow cloud shadows sliding over the land (two layers, soft edges)
	vec2 cp = world_pos.xz * 0.0045 + TIME * vec2(0.0035, 0.0021);
	float cl = texture(noise_tex, cp).r * 0.65 + texture(noise_tex, cp * 2.3 + vec2(0.4, 0.1)).r * 0.35;
	col *= 1.0 - smoothstep(0.52, 0.68, cl) * cloud_shadow;

	// grains that catch the light as the camera moves
	float grain = texture(noise_tex, p * 1.9 + VIEW.xy * 0.035).r;
	float glint = smoothstep(0.86, 0.95, grain) * near * max(sand_w, rock_w * 0.6);
	EMISSION = vec3(1.0, 0.97, 0.9) * glint * glitter;

	// texture normals: map space (u = +x, v = +z) perturbs the world normal
	vec3 wn = normalize(world_nrm + vec3(dn.x, 0.0, -dn.y) * detail_normal * ud * (1.0 - wet));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(wn, 0.0)).xyz, ud));
	// derivative bump mapping (Mikkelsen) in view space — no tangents required
	float hb = h * bump * bump_strength * near * (1.0 - 0.7 * ud);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float hx = dFdx(hb);
	float hy = dFdy(hb);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
