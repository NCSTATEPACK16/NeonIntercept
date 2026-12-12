shader_type canvas_item;
render_mode blend_add, unshaded;
// Plasma Nova fireball (DESIGN §11, S4.2): animated fbm on a quad that spans the cloud's radius.
// Per-cloud values arrive in the vertex colour: r = seed (0..1), g = hold flicker (0..1),
// b = growth (0..1), a = fade. Colour ramp #B26BFF → #FF4FD8 with a pale core.

uniform vec4 color_a : source_color = vec4(0.698, 0.420, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.310, 0.847, 1.0);
uniform vec4 color_core : source_color = vec4(1.0, 0.92, 1.0, 1.0);
uniform float brightness = 0.85;

varying vec4 params;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	params = COLOR;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	if (r > 1.0) {
		discard;
	}
	float seed = params.r * 61.0;
	float t = TIME * 0.9 + seed;
	vec2 q = c * 2.4 + vec2(seed, seed * 0.37);
	// Domain-warped fbm: two noise fields bend the third, so the fire churns.
	vec2 warp = vec2(fbm(q + vec2(t * 0.55, 0.0)), fbm(q + vec2(3.1, -t * 0.5)));
	float churn = fbm(q + warp * 1.7 + vec2(0.0, -t * 0.35));
	float body = 1.0 - smoothstep(0.35, 1.0, r);
	float heat = clamp(churn * 1.25 * (0.45 + 0.75 * body) + (1.0 - r) * 0.25, 0.0, 1.0);
	vec3 col = mix(color_a.rgb, color_b.rgb, smoothstep(0.3, 0.75, heat));
	col = mix(col, color_core.rgb, smoothstep(0.78, 1.0, heat) * 0.55);
	float flicker = 1.0 - 0.22 * params.g * (0.5 + 0.5 * sin(TIME * 23.0 + seed * 5.0));
	float edge = 1.0 - smoothstep(0.86, 1.0, r);
	float alpha = heat * edge * flicker * params.a * (0.55 + 0.45 * params.b) * brightness;
	COLOR = vec4(col, alpha);
}
