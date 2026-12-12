class_name FxSettings
## Presentation-only accessibility switches (DESIGN §14), set by Main.apply_settings() from the
## save. Read by the view and post layers; the sim never sees them.

## Reduce Flashes: no white flash frames, chromatic aberration halved.
static var reduce_flashes: bool = false
const REDUCED_CHROMA := 0.5


## Multiplier for every chromatic-aberration amount.
static func chroma_scale() -> float:
	return REDUCED_CHROMA if reduce_flashes else 1.0
