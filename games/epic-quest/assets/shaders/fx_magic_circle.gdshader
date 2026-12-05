// Rotating rune circle under a casting hero: two rings, tick marks, a
// hexagram and orbiting runes. Additive, so it glows on any ground.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.5, 0.6, 1.0, 1.0);
uniform float alpha = 1.0;        // fade in / out
uniform float spin = 0.0;         // radians, animated from script
uniform float complexity = 1.0;   // 0 = simple ring (heavy attacks), 1 = full circle

float ring(float d, float r, float w) {
	return smoothstep(w, 0.0, abs(d - r));
}

float seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return smoothstep(w, 0.0, length(pa - ba * h));
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (d > 1.0) {
		discard;
	}
	float a = 0.0;
	a += ring(d, 0.96, 0.025);
	a += ring(d, 0.86, 0.012) * 0.8;
	// tick marks between the outer rings, spinning one way
	vec2 q = rot(p, spin);
	float ang = atan(q.y, q.x);
	float ticks = smoothstep(0.75, 1.0, abs(sin(ang * 24.0))) * step(0.87, d) * step(d, 0.95);
	a += ticks * 0.7;
	// hexagram, spinning the other way
	vec2 h = rot(p, -spin * 0.6);
	float star = 0.0;
	for (int i = 0; i < 6; i++) {
		float a0 = float(i) * 2.0943951 * 0.5 * 2.0;
		vec2 v0 = vec2(cos(a0), sin(a0)) * 0.84;
		vec2 v1 = vec2(cos(a0 + 2.0943951), sin(a0 + 2.0943951)) * 0.84;
		star = max(star, seg(h, v0, v1, 0.014));
		float b0 = a0 + 1.0471976;
		vec2 w0 = vec2(cos(b0), sin(b0)) * 0.84;
		vec2 w1 = vec2(cos(b0 + 2.0943951), sin(b0 + 2.0943951)) * 0.84;
		star = max(star, seg(h, w0, w1, 0.014));
	}
	a += star * complexity;
	a += ring(d, 0.42, 0.012) * complexity;
	// orbiting rune dots
	vec2 r = rot(p, spin * 1.7);
	float runes = 0.0;
	for (int i = 0; i < 8; i++) {
		float ra = float(i) * 0.7853982;
		vec2 c = vec2(cos(ra), sin(ra)) * 0.64;
		runes = max(runes, smoothstep(0.05, 0.02, length(r - c)));
	}
	a += runes * complexity;
	// soft inner glow
	a += (1.0 - smoothstep(0.0, 1.0, d)) * 0.18;
	ALBEDO = mix(color.rgb, vec3(1.0), 0.25) * 1.8;
	ALPHA = clamp(a * alpha * color.a, 0.0, 1.0);
}
