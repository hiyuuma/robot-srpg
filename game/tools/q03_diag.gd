extends SceneTree
var _done := false
func _process(_dt: float) -> bool:
	if _done:
		return true
	if root.get_node_or_null("GameAudio") == null:
		return false
	_done = true
	var impl: RefCounted = load("res://tools/q03_diag_impl.gd").new()
	impl.run(self)
	quit(0)
	return true
