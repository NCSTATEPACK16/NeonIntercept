class_name WebHooks
extends RefCounted
## Bridge to the browser page. The web smoke test (tools/web/smoke.mjs) reads these globals:
##   window.__NEON_READY (bool), window.__NEON_STATE (String), window.__NEON_SHOTS (int).
## Every call is a no-op outside web builds, so game code can call them unconditionally.


static func mark_ready() -> void:
	_eval("window.__NEON_READY = true;")


static func set_state(state: String) -> void:
	_eval("window.__NEON_STATE = %s;" % JSON.stringify(state))


static func set_shots(count: int) -> void:
	_eval("window.__NEON_SHOTS = %d;" % count)


static func _eval(code: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(code, true)
