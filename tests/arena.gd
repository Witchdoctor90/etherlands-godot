extends SceneTree
## The arena: waves come, a brute every fifth, the record stays, one life and no gems.

var _frame := 0
var _errors := 0
var _app: Node
var _brutes := 0
var _powers := 0
var _gems := 0
var _done := false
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
	var run: Node = _app.run
	if _frame == 3:
		var Arena: GDScript = load("res://game/arena.gd")
		for number in range(2, 61):
			_check(Arena.hardness(number) > Arena.hardness(number - 1) and Arena.crowd(number) >= Arena.crowd(number - 1), "wave %d is harder" % number)
		save.data.erase("arena_best")
		save.data["intro_seen"] = true
		save.data["tutorial_seen"] = true
		_gems = store.gems
		_app.act("@arena")
		return false
	if _frame < 10 or _done:
		if _done and _frame == _over + 120:
			_check(_app.current() == "RunDefeat", "the defeat screen: " + _app.current())
			# A run is counted on the way off its last screens.
			_app.open_menu()
			_app.abandon_saved()
			_check(save.data.get("arena_best", 0) == 10, "the record: %s" % save.data.get("arena_best", 0))
			_check(store.gems == _gems, "no gems from the arena")
			print("arena: errors=%d" % _errors)
			quit(1 if _errors > 0 else 0)
		return false
	if _app.current() == "Boon":
		_powers += 1
		var picks: Array = _app.services.boons()
		_app.act("@do:boon:" + picks[0])
		return false
	_check(run.mode == "arena" and run.cells.size() == 1, "one hall")
	run.hero().hp = run.hero().max_hp
	# A weapon nobody takes is there through the rest and gone with the next wave.
	if run.arena_done == 3 and not run._enemies.is_empty() and run.arena._live:
		_check(run.loot.arms.is_empty(), "the weapon left behind is gone")
	if run.arena_done == 3 and not run.arena._live and _frame % 40 == 20:
		_check(run.loot.arms.size() == 1, "a weapon after the third wave: %d" % run.loot.arms.size())
	# Every foe falls a moment after it comes.
	if _frame % 40 == 0:
		if run.boss() != null:
			_brutes += 1
		for enemy: Node in run._enemies:
			enemy.hp = 0
	if run.arena_done == 7 and _brutes == 1:
		# The app is closed between waves and opened again: the run goes on from there.
		run.checkpoint()
		_app.open_menu()
		_app.act("@continue")
		_check(_app.run.arena_done == 7 and _app.run.mode == "arena", "goes on after a restart")
		_brutes += 1
		_powers += 0
	if run.arena_done == 10 and not _done:
		_check(_brutes >= 2, "brutes on every fifth: %d" % _brutes)
		_check(_powers >= 1, "a power after a brute: %d" % _powers)
		_check(run.floor_number == 2, "deeper foes: %d" % run.floor_number)
		_done = true
		_over = _frame
		_app.run.hero().died.emit()
	if _frame > 8000:
		_check(false, "stuck at wave %d, screen %s" % [run.arena_done, _app.current()])
		quit(1)
	return false
