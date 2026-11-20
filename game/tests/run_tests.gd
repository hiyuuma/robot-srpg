## Headless test runner.
## Usage: godot --headless --path game --script tests/run_tests.gd [filter]
## Each test file runs on its own frame so a script error in one file
## aborts only that file (counted as FAIL), not the whole run.
extends SceneTree

var _pass := 0
var _fail := 0
var _failures: Array = []
var _queue: Array = []
var _running := ""

func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var dir := DirAccess.open("res://tests")
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and (filter == "" or f.contains(filter)):
			_queue.append(f)
	_queue.sort()

func _process(_dt: float) -> bool:
	if _running != "":
		_fail += 1
		_failures.append(_running + " (aborted by script error)")
		print("[FAIL] " + _running + " aborted by script error")
		_running = ""
	if _queue.is_empty():
		print("----")
		print("TOTAL: %d PASS, %d FAIL" % [_pass, _fail])
		for x in _failures:
			print("  FAIL: " + x)
		quit(0 if _fail == 0 else 1)
		return true
	var f: String = _queue.pop_front()
	_running = f
	var scr: Variant = load("res://tests/" + f)
	var inst: RefCounted = scr.new()
	inst.run(self)
	_running = ""
	return false

func ok(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		_failures.append("%s: %s" % [_running, label])
		print("[FAIL] %s: %s" % [_running, label])

func eq(a: Variant, b: Variant, label: String) -> void:
	ok(a == b, "%s (expected %s, got %s)" % [label, str(b), str(a)])

func ne(a: Variant, b: Variant, label: String) -> void:
	ok(a != b, "%s (both %s)" % [label, str(a)])

func approx(a: float, b: float, eps: float, label: String) -> void:
	ok(absf(a - b) <= eps, "%s (expected ~%s, got %s)" % [label, str(b), str(a)])

func between(a: float, lo: float, hi: float, label: String) -> void:
	ok(a >= lo and a <= hi, "%s (got %s not in [%s,%s])" % [label, str(a), str(lo), str(hi)])
