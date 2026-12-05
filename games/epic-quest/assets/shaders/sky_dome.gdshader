// Stylised sky with day/night gradient, sun and moon discs, stars and drifting clouds.
shader_type sky;

uniform vec3 top_day : source_color = vec3(0.24, 0.50, 0.92);
uniform vec3 horizon_day : source_color = vec3(0.72, 0.86, 1.0);
uniform vec3 top_night : source_color = vec3(0.02, 0.03, 0.10);
uniform vec3 horizon_night : source_color = vec3(0.10, 0.10, 0.25);
uniform vec3 sunset : source_color = vec3(1.0, 0.55, 0.30);
uniform float day_amount = 1.0;     // 0 night .. 1 day
uniform float sunset_amount = 0.0;
uniform float cloud_cover = 0.35;
uniform sampler2D noise_tex : hint_default_black, filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 dir = EYEDIR;
	float h = clamp(dir.y, 0.0, 1.0);
	vec3 top = mix(top_night, top_day, day_amount);
	vec3 hor = mix(horizon_night, horizon_day, day_amount);
	hor = mix(hor, sunset, sunset_amount * (1.0 - h));
	vec3 col = mix(hor, top, pow(h, 0.55));
	if (dir.y < 0.0) {
		col = mix(hor, hor * 0.45, clamp(-dir.y * 3.0, 0.0, 1.0));
	}
	// sun
	float sd = dot(dir, LIGHT0_DIRECTION);
	if (LIGHT0_ENABLED) {
		col += LIGHT0_COLOR * smoothstep(0.9993, 0.9997, sd) * 4.0 * day_amount;
		col += LIGHT0_COLOR * pow(max(sd, 0.0), 120.0) * 0.6 * day_amount;
	}
	// moon opposite to the sun
	float md = dot(dir, -LIGHT0_DIRECTION);
	col += vec3(0.85, 0.9, 1.0) * smoothstep(0.9990, 0.9994, md) * (1.0 - day_amount) * 1.5;
	// stars
	vec2 suv = dir.xz / max(dir.y, 0.05) * 6.0;
	float star = step(0.985, texture(noise_tex, suv * 0.9).r) * (1.0 - day_amount) * h;
	col += vec3(star);
	// clouds
	if (dir.y > 0.0) {
		vec2 cuv = dir.xz / (dir.y + 0.15) * 0.35 + vec2(TIME * 0.004, TIME * 0.002);
		float c = texture(noise_tex, cuv).r * 0.7 + texture(noise_tex, cuv * 2.7).r * 0.3;
		float cl = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.25, c) * smoothstep(0.0, 0.25, dir.y);
		vec3 ccol = mix(vec3(0.18, 0.2, 0.3), vec3(1.0), day_amount);
		ccol = mix(ccol, sunset, sunset_amount * 0.6);
		col = mix(col, ccol, cl * 0.85);
	}
	COLOR = col;
}
