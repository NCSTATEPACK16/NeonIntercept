class_name WebHooks
extends RefCounted
## Bridge to the browser page. The web smoke test (tools/web/smoke.mjs) reads these globals:
##   window.__NEON_READY (bool), window.__NEON_STATE (String), window.__NEON_SHOTS (int).
## Every call is a no-op outside web builds, so game code can call them unconditionally.
## The last values are mirrored in static vars so native tests can assert what the page would see.

static var is_ready: bool = false
static var last_state: String = ""
static var last_shots: int = 0


static func mark_ready() -> void:
	is_ready = true
	_eval("window.__NEON_READY = true;")


static func set_state(state: String) -> void:
	last_state = state
	_eval("window.__NEON_STATE = %s;" % JSON.stringify(state))


static func set_shots(count: int) -> void:
	last_shots = count
	_eval("window.__NEON_SHOTS = %d;" % count)


static func _eval(code: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(code, true)


## True when the page was opened with ?autotest=1 (web smoke) or the game got --autotest.
## Autotest skips first-run panels and other one-time interstitials.
static func is_autotest() -> bool:
	if OS.get_cmdline_user_args().has("--autotest"):
		return true
	if OS.has_feature("web"):
		# The bridge hands a JS boolean back as an int, so ask for a string (V2.1 fix: comparing the
		# result with `true` was always false, and autotest was never detected on the web).
		var found: Variant = JavaScriptBridge.eval(
			"new URLSearchParams(window.location.search).has('autotest') ? 'yes' : 'no'", true)
		return str(found) == "yes"
	return false
