shader_type canvas_item;
// Phosphor persistence (DESIGN §11): shows the afterglow buffer additively. The buffer's alpha is
// meaningless (it accumulates), so only rgb is used.
render_mode blend_add, unshaded;

uniform float intensity : hint_range(0.0, 2.0) = 0.6;

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb * intensity, 1.0);
}
