class_name AfterglowFade
extends Node2D
## Lives in World just below the Fx layer, on a visibility layer only the afterglow buffer renders.
## Each frame it darkens the persisted buffer by a frame-rate independent amount, so old FX fade
## out like phosphor (DESIGN §11).

## Seconds for the persisted glow to fall to 1/e.
const DECAY_SECONDS := 0.32
## Covers any view of the world.
const COVER := Rect2(-20000.0, -20000.0, 40000.0, 40000.0)

var _alpha: float = 0.0


func _ready() -> void:
	visibility_layer = Afterglow.FADE_BIT


func _process(delta: float) -> void:
	_alpha = 1.0 - exp(-delta / DECAY_SECONDS)
	queue_redraw()


func _draw() -> void:
	draw_rect(COVER, Color(0.0, 0.0, 0.0, _alpha))
