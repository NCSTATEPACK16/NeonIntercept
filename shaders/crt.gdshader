shader_type canvas_item;
render_mode unshaded;
// CRT post (DESIGN §11, S4.2): subtle barrel curvature (≤ 0.02), scanlines, an RGB aperture mask,
// a mild vignette, edge chroma and a cheap bloom (bright-pass over 8 taps). `intensity` 0 = off.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec2 view_size = vec2(1440.0, 1080.0);
uniform float curvature : hint_range(0.0, 0.02) = 0.02;
// Scanlines per screen height (logical lines, so they don't alias on Retina).
uniform float line_count = 540.0;
uniform float scanline_strength = 0.16;
uniform float mask_strength = 0.07;
uniform float vignette = 0.28;
// Edge RGB fringe in window px at the corners (Reduce Flashes halves it).
uniform float chroma = 1.2;
uniform float bloom_threshold = 0.5;
uniform float bloom_strength = 0.45;
// Bloom tap radius in window px.
uniform float bloom_radius = 3.0;

vec3 grab(vec2 uv) {
	return texture(screen_texture, uv).rgb;
}

vec3 bright(vec2 uv) {
	return max(grab(uv) - vec3(bloom_threshold), vec3(0.0));
}

void fragment() {
	vec2 c = SCREEN_UV * 2.0 - 1.0;
	float k = curvature * intensity;
	vec2 bent = c * (1.0 + k * dot(c, c));
	vec2 uv = bent * 0.5 + 0.5;
	vec3 base = grab(SCREEN_UV);
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(base * (1.0 - intensity), 1.0);
	} else {
		vec2 fringe = bent * chroma / view_size;
		vec3 col = vec3(grab(uv - fringe).r, grab(uv).g, grab(uv + fringe).b);
		vec2 step_uv = bloom_radius / view_size;
		vec3 glow = vec3(0.0);
		glow += bright(uv + vec2(step_uv.x, 0.0));
		glow += bright(uv - vec2(step_uv.x, 0.0));
		glow += bright(uv + vec2(0.0, step_uv.y));
		glow += bright(uv - vec2(0.0, step_uv.y));
		glow += bright(uv + step_uv * 2.2);
		glow += bright(uv - step_uv * 2.2);
		glow += bright(uv + vec2(step_uv.x, -step_uv.y) * 2.2);
		glow += bright(uv + vec2(-step_uv.x, step_uv.y) * 2.2);
		col += glow * (bloom_strength / 8.0);
		float scan = 0.5 + 0.5 * cos(uv.y * line_count * TAU);
		col *= 1.0 - scanline_strength * scan;
		float column = mod(FRAGCOORD.x, 3.0);
		vec3 mask = vec3(column < 1.0 ? 1.0 : 0.0, (column >= 1.0 && column < 2.0) ? 1.0 : 0.0,
			column >= 2.0 ? 1.0 : 0.0);
		col *= mix(vec3(1.0), 0.75 + 0.5 * mask, mask_strength / 0.25);
		col *= 1.0 - vignette * dot(c, c) * 0.5;
		COLOR = vec4(mix(base, col, intensity), 1.0);
	}
}
