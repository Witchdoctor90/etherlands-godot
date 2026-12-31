extends SceneTree
## godot --headless --fixed-fps 60 -s tests/farewell.gd : the last words of a boss, left, skipped and sat through.

var _app: Node
var _frame := 0
var _errors := 0
var _clock := 0.0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _kill(id: String) -> void:
	var run: Node = _app.run
	run.cells[run.at]["type"] = "boss"
	run.cells[run.at]["cleared"] = false
	run._room.set_locked(true)
	run._spawn_boss("boss", id)
	run._boss.hp = 0.0


func _tap() -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(200, 100)
	_app.run._input(touch)


func _process(_delta: float) -> bool:
	_frame += 1
	var run: Node = _app.run
	match _frame:
		3:
			_app.act("@lobby")
			_app.open_menu()
			_app.act("@run")
		30:
			_kill("golem")
		60:
			_check(run._farewell != null, "the scene is on")
			_clock = run._time
			_app.pause()
			var saved: Dictionary = load("res://game/run_save.gd").read()
			_check(run._farewell == null, "a pause ends the scene")
			_check(saved["cells"][saved["at"]]["cleared"], "the save knows that the boss is beaten")
			_check(run.bosses_slain == 1, "counted once")
			_app.act("@resume")
		90:
			_check(run._enemies.is_empty() and not run._room.locked, "the room stays open")
			_check(run._camera.get_parent() == run.hero(), "the camera is back")
			_kill("lich")
		93, 98, 103, 108, 113, 118, 123, 128, 133, 138, 143, 148, 153, 158, 163, 168, 173, 178:
			_tap()
			_check(run._farewell != null and run._farewell_changes, "taps left over from the fight cut nothing")
		150:
			_check(run._farewell.animation == &"change", "the shard leaves it before a word is said")
		200:
			_tap()
			_check(run._farewell_changes, "still too soon")
		235:
			_tap()
			_check(not run._farewell_changes and run._farewell.animation == &"peace" and run._hud._talk.size() == 2, "a tap cuts the change, not the words")
		295:
			_clock = run._time
			_check(run._hud.typing(), "the words are still coming")
			_tap()
			_check(run._hud._talk.size() == 2 and not run._hud.typing(), "a tap shows the whole line first")
		355:
			_tap()
			_check(run._hud._talk.size() == 1 and not run._farewell_falls, "a tap turns one line")
			_tap()
			_check(run._hud._talk.size() == 1, "and not two at once")
		415:
			run._hud.finish()
		475:
			_tap()
			_check(run._farewell_falls and not run._hud.talking(), "the last line, and it goes")
			_tap()
			_check(run._farewell != null, "the end is not cut by the same tap")
		532:
			_check(is_equal_approx(run._time, _clock), "the clock stands still")
			_tap()
			_check(run._farewell == null, "another one ends it")
		545:
			_check(not run._room.locked and run.bosses_slain == 2, "cleared after the skip")
			_kill("lich")
		760:
			_check(run._hud._talk.size() == 1, "the long story is told once")
			print("farewell: errors=%d" % _errors)
			quit(1 if _errors > 0 else 0)
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)
