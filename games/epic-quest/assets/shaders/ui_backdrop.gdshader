shader_type canvas_item;
// Window backdrop: the game behind is blurred and washed in violet, with a
// soft vignette (the "blurred castle" look of the reference menus).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.20, 0.10, 0.40, 1.0);
uniform float tint_amount = 0.42;
uniform float blur_lod = 3.0;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 6.0;
	vec3 c = textureLod(screen_tex, SCREEN_UV, blur_lod).rgb * 0.4;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, px.y), blur_lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y), blur_lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y), blur_lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, -px.y), blur_lod).rgb * 0.15;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(c, tint.rgb * (0.6 + lum * 1.4), tint_amount);
	float v = smoothstep(0.95, 0.25, distance(UV, vec2(0.5)));
	col *= mix(0.55, 1.0, v);
	COLOR = vec4(col, 1.0);
}
