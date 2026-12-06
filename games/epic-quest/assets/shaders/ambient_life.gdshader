// Small life around the hero (update 1.7): butterflies with flapping wings
// (mode 0) and glowing fireflies / light motes (mode 1). Used by CPUParticles3D,
// so INSTANCE_ID gives each particle its own rhythm and COLOR its tint.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

uniform int mode = 0;
uniform float glow = 3.0;

varying vec2 wing_uv;
varying float inst_id;

void vertex() {
	float id = float(INSTANCE_ID);
	inst_id = id;
	float t = TIME;
	if (mode == 0) {
		// wings hinge on the body (x = 0) and beat quickly, with short glides
		float beat = sin(t * 15.0 + id * 1.7);
		float glide = smoothstep(0.6, 0.9, sin(t * 0.9 + id * 2.3));
		float a = mix(beat * 1.1, 0.25, glide);
		float side = sign(VERTEX.x);
		float r = abs(VERTEX.x);
		VERTEX.x = side * r * cos(a);
		VERTEX.y += r * sin(a);
		VERTEX.y += sin(t * 2.6 + id * 0.9) * 0.18;
		wing_uv = UV;
	} else {
		// camera-facing glowing point that drifts and bobs
		VERTEX.y += sin(t * 1.3 + id * 2.1) * 0.25;
		VERTEX.x += sin(t * 0.7 + id * 1.3) * 0.2;
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		wing_uv = UV;
	}
}

void fragment() {
	if (mode == 0) {
		// rounded wing with a darker rim and a bright eye spot
		vec2 q = vec2(abs(wing_uv.x - 0.5) * 2.0, wing_uv.y);
		float upper = length((q - vec2(0.55, 0.32)) / vec2(0.5, 0.36));
		float lower = length((q - vec2(0.45, 0.74)) / vec2(0.38, 0.28));
		float shape = min(upper, lower);
		if (shape > 1.0 || q.x < 0.04) {
			discard;
		}
		vec3 c = COLOR.rgb;
		c = mix(c, c * 0.25, smoothstep(0.75, 0.95, shape));
		c = mix(c, vec3(1.0), smoothstep(0.18, 0.05, length(q - vec2(0.6, 0.3))) * 0.8);
		ALBEDO = c;
		ROUGHNESS = 0.6;
		BACKLIGHT = c * 0.5;
	} else {
		float d = length(wing_uv - vec2(0.5));
		float a = smoothstep(0.5, 0.0, d);
		if (a < 0.02) {
			discard;
		}
		float pulse = 0.6 + 0.4 * sin(TIME * 2.4 + inst_id * 3.7);
		ALBEDO = COLOR.rgb;
		EMISSION = COLOR.rgb * glow * pulse * a;
		ALPHA = a * COLOR.a;
	}
}
