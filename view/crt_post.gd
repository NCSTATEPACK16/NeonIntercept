class_name CrtPost
extends ColorRect
## CRT post (DESIGN §11, S4.2): a full-screen rect over the world, under the HUD, after a
## BackBufferCopy so it sees the shockwave pass. Off = hidden (no full-screen pass at all).

const SHADER_PATH := "res://shaders/crt.gdshader"
## Edge fringe in window px (halved by Reduce Flashes).
const CHROMA_PX := 1.2
const INTENSITY := 1.0

var enabled: bool = true
var _mat: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH) as Shader
	_mat.set_shader_parameter(&"intensity", INTENSITY)
	material = _mat
	set_enabled(enabled)


func set_enabled(on: bool) -> void:
	enabled = on
	visible = on


func _process(_delta: float) -> void:
	if not enabled:
		return
	_mat.set_shader_parameter(&"view_size", Vector2(get_window().size))
	_mat.set_shader_parameter(&"chroma", CHROMA_PX * FxSettings.chroma_scale())
