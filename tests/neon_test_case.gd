class_name NeonTestCase
extends RefCounted
## Base class for every test file. tests/run_tests.gd discovers files named test_*.gd and runs
## each method named test_* (sync or coroutine). Use expect_* helpers; a test passes when no
## expectation failed. Nodes added through spawn()/instantiate_scene() are freed after each test.

var tree: SceneTree
## Runner arguments after `--`, e.g. {"seeds": "10"} from --seeds=10.
var args: Dictionary = {}

var _failures: PackedStringArray = PackedStringArray()
var _spawned: Array[Node] = []


## Optional per-test hooks.
func before_each() -> void:
	pass


func after_each() -> void:
	pass


# ---------------------------------------------------------------- expectations

func check(condition: bool, message: String) -> bool:
	if not condition:
		_failures.append(message)
	return condition


func expect_true(condition: bool, message: String = "expected true") -> bool:
	return check(condition, message)


func expect_false(condition: bool, message: String = "expected false") -> bool:
	return check(not condition, message)


func expect_eq(actual: Variant, expected: Variant, message: String = "") -> bool:
	return check(_same(actual, expected),
		"%s: expected %s, got %s" % [message, var_to_str(expected), var_to_str(actual)])


func expect_near(actual: float, expected: float, tolerance: float, message: String = "") -> bool:
	return check(absf(actual - expected) <= tolerance,
		"%s: expected %.4f ± %.4f, got %.4f" % [message, expected, tolerance, actual])


func expect_lt(actual: float, limit: float, message: String = "") -> bool:
	return check(actual < limit, "%s: expected < %.4f, got %.4f" % [message, limit, actual])


func expect_gt(actual: float, limit: float, message: String = "") -> bool:
	return check(actual > limit, "%s: expected > %.4f, got %.4f" % [message, limit, actual])


func fail(message: String) -> void:
	_failures.append(message)


# ---------------------------------------------------------------- scene helpers

func spawn(node: Node) -> Node:
	tree.root.add_child(node)
	_spawned.append(node)
	return node


func instantiate_scene(path: String) -> Node:
	var packed := load(path) as PackedScene
	if packed == null:
		fail("cannot load scene %s" % path)
		return null
	return spawn(packed.instantiate())


func wait_frames(count: int) -> void:
	for _i: int in count:
		await tree.process_frame


# ---------------------------------------------------------------- runner API

func get_failures() -> PackedStringArray:
	return _failures


func reset_failures() -> void:
	_failures = PackedStringArray()


func cleanup() -> void:
	for node: Node in _spawned:
		if is_instance_valid(node):
			node.queue_free()
	_spawned.clear()
	await tree.process_frame
	await tree.process_frame


static func _same(a: Variant, b: Variant) -> bool:
	var numeric: Array[int] = [TYPE_INT, TYPE_FLOAT]
	var type_a := typeof(a)
	var type_b := typeof(b)
	if type_a in numeric and type_b in numeric:
		return is_equal_approx(float(a), float(b))
	if type_a != type_b:
		return false
	return a == b
