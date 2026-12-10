extends NeonTestCase
## S1.6 ship check: export presets carry what the web build and the iOS export need.


func _presets() -> ConfigFile:
	var cfg := ConfigFile.new()
	var err := cfg.load("res://export_presets.cfg")
	expect_eq(err, OK, "export_presets.cfg loads")
	return cfg


func _section_for(cfg: ConfigFile, platform: String) -> String:
	for section: String in cfg.get_sections():
		if section.ends_with(".options"):
			continue
		if str(cfg.get_value(section, "platform", "")) == platform:
			return section
	return ""


func test_web_preset_is_single_threaded() -> void:
	var cfg := _presets()
	var web := _section_for(cfg, "Web")
	if not expect_true(not web.is_empty(), "Web preset exists"):
		return
	expect_eq(str(cfg.get_value(web, "name")), "Web", "preset name used by verify G5")
	expect_false(bool(cfg.get_value(web + ".options", "variant/thread_support", true)), "single-threaded web export")


func test_ios_preset_identity() -> void:
	var cfg := _presets()
	var ios := _section_for(cfg, "iOS")
	if not expect_true(not ios.is_empty(), "iOS preset exists"):
		return
	var opts := ios + ".options"
	expect_eq(str(cfg.get_value(opts, "application/bundle_identifier", "")), "com.ncstatepack16.neonintercept", "bundle id")
	expect_eq(str(cfg.get_value(opts, "application/app_store_team_id", "")), "Q82SM8NY2Y", "team id (D017)")
	expect_eq(str(cfg.get_value(opts, "application/short_version", "")),
		str(ProjectSettings.get_setting("application/config/version")), "short version matches the project version")
	expect_true(not str(cfg.get_value(opts, "application/version", "")).is_empty(), "build number filled")
	expect_eq(int(cfg.get_value(opts, "application/targeted_device_family", -1)), 2, "universal iPhone + iPad (D019)")
	expect_eq(str(cfg.get_value(opts, "application/name", "")), "Neon Intercept", "display name")
