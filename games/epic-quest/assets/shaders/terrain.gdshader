// Splat terrain: vertex colour weights (r = path, g = rock, b = sand, a = meadow flowers)
// blended with procedural noise so no tiling textures are needed.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec3 grass_a : source_color = vec3(0.30, 0.58, 0.18);
uniform vec3 grass_b : source_color = vec3(0.46, 0.70, 0.22);
uniform vec3 path_col : source_color = vec3(0.62, 0.48, 0.30);
uniform vec3 rock_col : source_color = vec3(0.46, 0.45, 0.44);
uniform vec3 sand_col : source_color = vec3(0.84, 0.76, 0.52);
uniform vec3 flower_col : source_color = vec3(0.95, 0.85, 0.35);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.045;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(noise_tex, world_pos.xz * noise_scale).r;
	float n2 = texture(noise_tex, world_pos.xz * noise_scale * 6.0).r;
	float n3 = texture(noise_tex, world_pos.xz * noise_scale * 23.0).r;
	vec3 grass = mix(grass_a, grass_b, smoothstep(0.3, 0.7, n1));
	grass *= 0.85 + 0.3 * n2;
	vec3 col = grass;
	float slope = 1.0 - clamp(world_nrm.y, 0.0, 1.0);
	float rock_w = clamp(COLOR.g + smoothstep(0.35, 0.6, slope), 0.0, 1.0);
	float flowers = COLOR.a * step(0.82, n3) ;
	col = mix(col, flower_col * (0.8 + 0.4 * n2), flowers * 0.7);
	col = mix(col, path_col * (0.8 + 0.35 * n3), smoothstep(0.2, 0.75, COLOR.r + (n2 - 0.5) * 0.4));
	col = mix(col, sand_col * (0.9 + 0.2 * n3), smoothstep(0.2, 0.8, COLOR.b));
	col = mix(col, rock_col * (0.7 + 0.5 * n2), smoothstep(0.3, 0.8, rock_w));
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
