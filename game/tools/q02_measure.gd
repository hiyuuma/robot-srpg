## Q02 measurement harness: compare pilot offense_coef A=0.0 / B=0.5 / C=1.0
## Usage: godot --headless --path . --script tools/q02_measure.gd
##
## Thin loader: under --script the autoload globals (GameAudio) are only
## registered once the scene tree starts iterating, so scripts touching
## Party must be load()ed dynamically after that point (as run_tests does).
extends SceneTree

var _done := false

func _process(_dt: float) -> bool:
	if _done:
		return true
	if root.get_node_or_null("GameAudio") == null:
		return false
	_done = true
	var impl: RefCounted = load("res://tools/q02_impl.gd").new()
	impl.run(self)
	quit(0)
	return true
