## godot --headless -s tests/training.gd : the straw foes count damage and nothing is kept.
extends SceneTree

var _f := 0
var _app: Node
var _errors := 0
var _before := ""


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr(message)


func _saved() -> String:
	var data: Dictionary = root.get_node("SaveGame").data.duplicate(true)
	return JSON.stringify([data.get("essence"), data.get("meta", {}).get("quests"), data.get("meta", {}).get("counters")])


func _process(_d: float) -> bool:
	_f += 1
	var save: GDScript = load("res://game/run_save.gd")
	if _f == 4:
		for id: String in load("res://game/hints.gd").TEXT:
			load("res://game/meta.gd").section("hints")[id] = true
		for id: String in ["gun-pistol", "sw-0"]:
			if root.get_node("Data").weapons.has(id):
				load("res://game/meta.gd").seen("weapons")[id] = 1
		save.write({"hero_id": "knight", "floor_number": 2, "stage": 1})
		_app.open_lobby()
		_before = _saved()
		# No button: walking through the door of the hall is enough.
		_app.lobby._hero.position = load("res://game/room.gd").entrance(Vector2i.RIGHT) + Vector2(15, 0)
	if _f == 60:
		var run: Node = _app.run
		_check(run.mode == "training" and run._enemies.size() == 3, "no training room")
		var started: String = run._hero.weapon["id"]
		run._next_weapon(1)
		_check(run._weapon_list.size() == 1 or run._hero.weapon["id"] != started, "weapon does not change")
		run._next_weapon(-1)
		_check(run._hero.weapon["id"] == started, "weapon does not come back")
		run._hero.position = run._enemies[0].position + Vector2(0, 30)
	if _f > 60 and _f < 300:
		_app.run._controls._tap_left = 1.0
	if _f == 300:
		var run: Node = _app.run
		_check(run._training._total > 0, "no damage counted")
		_check(run._enemies.size() == 3, "a dummy fell")
		# And walking back through the other door returns.
		run._controls._tap_left = 0.0
		run._hero.position = load("res://game/room.gd").entrance(Vector2i.LEFT) - Vector2(15, 0)
	if _f == 380:
		_check(_app.run == null and _app.lobby != null, "pause does not leave")
		_check(save.read().get("floor_number") == 2, "the saved run is gone")
		_check(_saved() == _before, "training changed the save: %s -> %s" % [_before, _saved()])
		_keys()
		print("training: errors=%d" % _errors)
		quit(1 if _errors else 0)
	return false


## The button editor: a moved button is where the game then listens, and reset undoes it.
func _keys() -> void:
	_app.act("@keys")
	var editor: Control = _app._keys
	var from: Vector2 = editor.center_of("dodge")
	editor.press(from)
	editor.move_key("dodge", from + Vector2(-40, -30))
	editor.resize_key(1)
	_check(editor.center_of("dodge").distance_to(from + Vector2(-40, -30)) < 1.0, "the button does not move")
	_check(is_equal_approx(editor._grow("dodge"), 1.1), "the button does not grow")
	var live: Control = load("res://game/controls.gd").new()
	live.size = editor.size
	_check(live._button_center().distance_to(editor.center_of("dodge")) < 1.0, "the game has the old place")
	live.free()
	editor.reset()
	_check(editor.center_of("dodge").distance_to(from) < 1.0 and is_equal_approx(editor._grow("dodge"), 1.0), "reset does nothing")
	editor.press(editor.bar_rect(3).get_center())
	_check(_app._keys == null, "done does not close")
