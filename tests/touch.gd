## godot --headless -s tests/touch.gd : small buttons answer a finger that lands beside them.
extends SceneTree

var _f := 0
var _app: Node
var _errors := 0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr(message)


func _process(_d: float) -> bool:
	_f += 1
	if _f == 4:
		_app.stack.assign(["Main", "SettingsGraphics"])
		_app._show()
		var view: Control = _app._view
		var toggle: Dictionary = view.nodes(func(n: Dictionary) -> bool: return str(n.get("on", "")) == "@flip:shake")[0]
		var area: Rect2 = toggle["rect"]
		var beside := Vector2(area.get_center().x, area.position.y - 5)
		_check(str(view.target(area.get_center()).get("on", "")) == "@flip:shake", "the button itself misses")
		_check(str(view.target(beside).get("on", "")) == "@flip:shake", "a finger just above it misses")
		_check(str(view.target(area.get_center() - Vector2(200, 0)).get("on", "")) != "@flip:shake", "it answers from far away")
		toggle["op"] = 0.5
		toggle["t"] = []
		toggle.erase("on")
		_check(str(view.target(area.get_center()).get("on", "")) == "", "a switched off button lets a neighbour answer")
		print("touch: errors=%d" % _errors)
		quit(1 if _errors else 0)
	return false
