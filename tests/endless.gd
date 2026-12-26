extends SceneTree
## The endless run: shut until the good ending, floors come round harder, one life, a record.

var _frame := 0
var _errors := 0
var _app: Node
var _gems := 0
var _over := 0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _process(_delta: float) -> bool:
	_frame += 1
	var save: Node = root.get_node("SaveGame")
	var store: Node = root.get_node("Store")
	var Endless: GDScript = load("res://game/endless.gd")
	if _frame == 3:
		save.data["intro_seen"] = true
		save.data["tutorial_seen"] = true
		save.data["runs"] = 20
		save.data.erase("good_ending")
		save.data.erase("endless_best")
		_check(not Endless.open(), "shut before the ending")
		save.data["good_ending"] = true
		_check(Endless.open(), "open after it")
		_gems = store.gems
		_app.act("@endless")
	elif _frame == 20:
		var run: Node = _app.run
		_check(run.mode == "endless" and run.difficulty == 0, "the run")
		_check(run.revived, "one life")
		_check(run.floor_shown() == 1 and run.lap == 0, "starts at the top")
		# The last stage of the last floor leads back to the first, a round deeper.
		run.floor_number = 5
		run.stage = 2
		run.leave_floor()
		_check(run.floor_number == 1 and run.lap == 1 and run.floor_shown() == 6, "round two: %d %d" % [run.floor_number, run.lap])
		_check(Endless.hardness(1) > Endless.hardness(0) and Endless.crowd(1) > Endless.crowd(0), "harder")
		run.checkpoint()
		_app.open_menu()
		_app.act("@continue")
		_check(_app.run.lap == 1 and _app.run.mode == "endless", "goes on after a restart")
		_check(_app.run.stats()["floor"] == "6-1", "floor shown: " + _app.run.stats()["floor"])
	elif _frame == 40:
		_app.run.hero().died.emit()
		_over = _frame
	elif _over > 0 and _frame == _over + 120:
		_check(_app.current() == "RunDefeat", "the defeat screen: " + _app.current())
		_app.open_menu()
		_app.abandon_saved()
		_check(Endless.record() == "6-1", "the record: " + Endless.record())
		_check(store.gems == _gems, "no gems")
		_check(load("res://game/records.gd").of(save.data["hero"]).get("depth", 0) == 0, "apart from the hero's records")
		_app.open_lobby()
		_app._on_lobby("@room:arena")
		save.data.erase("good_ending")
		print("endless: errors=%d" % _errors)
		quit(1 if _errors > 0 else 0)
	elif _frame > 20 and _app.run and not _app.run.is_over():
		_app.run.hero().hp = _app.run.hero().max_hp
	return false
