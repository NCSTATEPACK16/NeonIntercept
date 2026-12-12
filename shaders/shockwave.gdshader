shader_type canvas_item;
render_mode unshaded;
// Screen-space shockwave rings (DESIGN §11, S4.2): up to 8 waves on one full-screen rect between
// the world and the HUD. Each wave pushes the image outward across a ring band and splits it into
// RGB fringes. Positions and sizes are in window pixels (the rect covers the whole window).

const int MAX_WAVES = 8;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
// xy centre, z ring radius, w amplitude (all window px).
uniform vec4 waves[MAX_WAVES];
uniform int wave_count = 0;
uniform vec2 view_size = vec2(1440.0, 1080.0);
// Band half-width = base + share × radius.
uniform float band_base = 10.0;
uniform float band_share = 0.28;
// Fringe width as a share of the displacement (Reduce Flashes halves it).
uniform float chroma = 0.45;
// A faint light band along each ring, per px of amplitude, so rings read over empty sky.
uniform float ring_light = 0.012;
uniform vec4 light_color : source_color = vec4(0.75, 0.95, 1.0, 1.0);

void fragment() {
	vec2 px = SCREEN_UV * view_size;
	vec2 offset = vec2(0.0);
	float light = 0.0;
	for (int i = 0; i < MAX_WAVES; i++) {
		if (i >= wave_count) {
			break;
		}
		vec4 w = waves[i];
		vec2 d = px - w.xy;
		float dist = length(d);
		float band = band_base + band_share * w.z;
		float x = (dist - w.z) / band;
		if (abs(x) < 1.0 && dist > 0.001) {
			// A smooth S-shaped push: compress just inside the ring, stretch just outside.
			float profile = sin(x * PI) * (1.0 - x * x);
			offset += (d / dist) * profile * w.w;
			float crest = 1.0 - abs(x);
			light += crest * crest * w.w * ring_light;
		}
	}
	vec2 uv_off = offset / view_size;
	vec2 fringe = uv_off * chroma;
	vec2 uv = SCREEN_UV - uv_off;
	float r = texture(screen_texture, uv - fringe).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv + fringe).b;
	COLOR = vec4(vec3(r, g, b) + light_color.rgb * light, 1.0);
}
