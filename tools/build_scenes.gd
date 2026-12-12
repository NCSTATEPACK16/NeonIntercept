extends SceneTree
## Generates every .tscn in the project from code. Never hand-edit generated scenes:
## change a builder here and re-run
##   godot --headless --path . -s res://tools/build_scenes.gd
## Prints "BUILD_SCENES OK" and quits 0 on success, or quits 1 on any failure.
## Add one _build_* function per scene. Always save through _save_scene().

const MAIN_SCRIPT := "res://game/main.gd"
const RUN_SCRIPT := "res://game/run_controller.gd"
const HUD_SCRIPT := "res://ui/hud.gd"
const CINEMA_SCRIPT := "res://ui/cinema_overlay.gd"
## World render layers, back to front (DESIGN §11).
## AfterglowFade sits just below Fx and only draws into the afterglow buffer (S4.1).
## FxEcho is a mirror of Fx drawn only into the afterglow buffer.
## Plasma draws the Plasma Nova fireballs (shader) under Fx's crisp rims (S4.2).
## Debris: kill shards, core flashes, shock and smoke rings (V2.2).
## Sparks: pooled CPUParticles2D bursts over the FX (S4.3).
const LAYERS: Array[String] = ["Backdrop", "Terrain", "Structures", "Entities", "Plasma", "AfterglowFade", "FxEcho",
	"Fx", "Debris", "Sparks", "Reticle"]
const LAYER_SCRIPTS: Array[String] = [
	"res://view/backdrop_layer.gd", "res://view/terrain_layer.gd", "res://view/structures_layer.gd",
	"res://view/entity_layer.gd", "res://view/plasma_layer.gd", "res://view/afterglow_fade.gd",
	"res://view/fx_layer.gd", "res://view/fx_layer.gd", "res://view/debris_layer.gd", "res://view/spark_pool.gd",
	"res://view/reticle_layer.gd",
]
const AFTERGLOW_SCRIPT := "res://view/afterglow.gd"
## Post layer, back to front (DESIGN §11): afterglow → shockwave → back-buffer copy → CRT.
const SHOCKWAVE_SCRIPT := "res://view/shockwave_post.gd"
const CRT_SCRIPT := "res://view/crt_post.gd"
const FEEL_SCRIPT := "res://game/game_feel.gd"
const SFX_SCRIPT := "res://audio/sfx_director.gd"
const MUSIC_SCRIPT := "res://audio/music_director.gd"
## Canvas visibility bits (must match Afterglow.FX_BIT / FADE_BIT): a node renders in a viewport
## only if it and all its parents share a bit with that viewport's cull mask.
const VIS_DEFAULT := 1
const VIS_FX := 1 << 1
const VIS_FADE := 1 << 2
## CanvasLayer order: world (0) < post (5) < HUD (10).
const POST_LAYER := 5
const HUD_LABELS: Array[String] = ["Score", "Wave", "Banner", "Hint"]
## Run screens on the HUD layer, back to front: [node name, script].
const SCREENS: Array[Array] = [
	["UpgradeStrip", "res://ui/upgrade_strip.gd"],
	["TallyPanel", "res://ui/tally_panel.gd"],
	["DraftScreen", "res://ui/draft_screen.gd"],
	["ModePanel", "res://ui/mode_panel.gd"],
	["TitleScreen", "res://ui/title_screen.gd"],
	["TitleLogo", "res://ui/title_logo.gd"],
]

var _ok: bool = true


func _initialize() -> void:
	_build_main()
	if _ok:
		print("BUILD_SCENES OK")
		quit(0)
	else:
		printerr("BUILD_SCENES FAILED")
		quit(1)


func _build_main() -> void:
	var root := Node2D.new()
	root.name = "Main"
	root.set_script(load(MAIN_SCRIPT))
	root.visibility_layer = VIS_DEFAULT | VIS_FX | VIS_FADE
	var run := Node.new()
	run.name = "RunController"
	run.set_script(load(RUN_SCRIPT))
	_add_unique(root, run)
	var feel := Node.new()
	feel.name = "GameFeel"
	feel.set_script(load(FEEL_SCRIPT))
	_add_unique(root, feel)
	var sfx := Node.new()
	sfx.name = "SfxDirector"
	sfx.set_script(load(SFX_SCRIPT))
	_add_unique(root, sfx)
	var music := Node.new()
	music.name = "MusicDirector"
	music.set_script(load(MUSIC_SCRIPT))
	_add_unique(root, music)
	var world := Node2D.new()
	world.name = "World"
	world.visibility_layer = VIS_DEFAULT | VIS_FX | VIS_FADE
	root.add_child(world)
	for i: int in LAYERS.size():
		var layer := Node2D.new()
		layer.name = LAYERS[i]
		layer.set_script(load(LAYER_SCRIPTS[i]))
		if layer.name == "FxEcho":
			layer.visibility_layer = VIS_FX
		elif layer.name == "AfterglowFade":
			layer.visibility_layer = VIS_FADE
		_add_unique(world, layer)
	var camera := Camera2D.new()
	camera.name = "Camera"
	camera.position = Vector2(720.0, 540.0)
	_add_unique(root, camera)
	var post := CanvasLayer.new()
	post.name = "Post"
	post.layer = POST_LAYER
	root.add_child(post)
	var afterglow := Node2D.new()
	afterglow.name = "Afterglow"
	afterglow.set_script(load(AFTERGLOW_SCRIPT))
	_add_unique(post, afterglow)
	_add_unique(post, _full_rect("Shockwave", SHOCKWAVE_SCRIPT))
	var copy := BackBufferCopy.new()
	copy.name = "CrtCopy"
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	post.add_child(copy)
	_add_unique(post, _full_rect("Crt", CRT_SCRIPT))
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUD"
	hud_layer.layer = 10
	root.add_child(hud_layer)
	# V2.4 wave cinematics sit just behind the HUD text.
	var cinema := Control.new()
	cinema.name = "Cinema"
	cinema.set_script(load(CINEMA_SCRIPT))
	cinema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cinema.set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_unique(hud_layer, cinema)
	var hud := Control.new()
	hud.name = "Hud"
	hud.set_script(load(HUD_SCRIPT))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_unique(hud_layer, hud)
	for label_name: String in HUD_LABELS:
		var label := Label.new()
		label.name = label_name
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(label)
	for screen: Array in SCREENS:
		var c := Control.new()
		c.name = str(screen[0])
		c.set_script(load(str(screen[1])))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c.name != "UpgradeStrip":
			c.set_anchors_preset(Control.PRESET_FULL_RECT)
		_add_unique(hud_layer, c)
	_save_scene(root, "res://scenes/Main.tscn")


## A full-window ColorRect running `script` (post passes).
func _full_rect(node_name: String, script: String) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.set_script(load(script))
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect


func _add_unique(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.unique_name_in_owner = true


## Packs `root` into `path`. Sets owners first (PackedScene.pack() silently drops nodes without
## an owner), frees `root`, then reloads the file and compares node counts.
func _save_scene(root: Node, path: String) -> void:
	_set_owner_recursive(root, root)
	var expected := _count_nodes(root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()
	if err != OK:
		_fail("pack failed for %s: %s" % [path, error_string(err)])
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	err = ResourceSaver.save(packed, path)
	if err != OK:
		_fail("save failed for %s: %s" % [path, error_string(err)])
		return
	if not _stabilise_unique_ids(path):
		return
	var reloaded := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if reloaded == null:
		_fail("reload failed for %s" % path)
		return
	var instance := reloaded.instantiate()
	var actual := _count_nodes(instance)
	instance.free()
	if actual != expected:
		_fail("%s: expected %d nodes after round-trip, got %d (owner not set?)" % [path, expected, actual])
		return
	print("  wrote %s (%d nodes)" % [path, actual])


## Godot 4.6+ stamps every node with a random `unique_id` when a scene is packed, so the same
## builder would write a different file on every run and dirty the committed scene (D025).
## Rewrite each id as a stable hash of the node's path within the scene.
func _stabilise_unique_ids(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		_fail("cannot read back %s" % path)
		return false
	var node_re := RegEx.new()
	node_re.compile('^\\[node name="([^"]+)"(?: type="[^"]+")?(?: parent="([^"]*)")?')
	var id_re := RegEx.new()
	id_re.compile(" unique_id=\\d+")
	var used: Dictionary = {}
	var out := PackedStringArray()
	for line: String in text.split("\n"):
		var node_match := node_re.search(line)
		if node_match != null and id_re.search(line) != null:
			var parent := node_match.get_string(2)
			var node_path := node_match.get_string(1) if parent.is_empty() else parent + "/" + node_match.get_string(1)
			var stable_id := (node_path.hash() & 0x3FFFFFFF) + 1
			while used.has(stable_id):
				stable_id += 1
			used[stable_id] = true
			line = id_re.sub(line, " unique_id=%d" % stable_id)
		out.append(line)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_fail("cannot rewrite %s" % path)
		return false
	file.store_string("\n".join(out))
	file.close()
	return true


func _set_owner_recursive(node: Node, scene_root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = scene_root
		_set_owner_recursive(child, scene_root)


func _count_nodes(node: Node) -> int:
	var total := 1
	for child: Node in node.get_children():
		total += _count_nodes(child)
	return total


func _fail(message: String) -> void:
	_ok = false
	printerr("BUILD_SCENES: " + message)
