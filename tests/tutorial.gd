## godot --headless -s tests/tutorial.gd : the guided run goes through all its rooms.
extends SceneTree

var _f := 0
var _app: Node
var _errors := 0
var _lesson := -1
var _since := 0
var _rewinds := 0
var _was_rewinding := false
var _reward := 0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr(message)


func _finish() -> void:
	print("tutorial: lessons=%d rewinds=%d errors=%d" % [_lesson + 1, _rewinds, _errors])
	quit(1 if _errors else 0)


func _process(_d: float) -> bool:
	_f += 1
	var save: Node = root.get_node("SaveGame")
	var run_save: GDScript = load("res://game/run_save.gd")
	if _f == 3:
		# Nothing is asked on a fresh install until the way down is taken.
		_app.open_menu()
		_check(_app.current() == "Main", "asked at launch: %s" % _app.current())
		_app.act("Loadout")
		_check(_app.current() == "TutorialOffer", "not offered at the first way down: %s" % _app.current())
		_app.act("@no_tutorial")
		_check(_app.current() == "Loadout", "skip does not go on: %s" % _app.current())
		save.data["tutorial_seen"] = false
		_app.open_menu()
		_app.act("Loadout")
		_reward = int(save.data["essence"])
		_app.act("@tutorial")
		_check(_app.run != null and _app.run.mode == "tutorial", "no tutorial run")
	if _f < 6:
		return false
	var run: Node = _app.run
	if run == null:
		_check(save.data.get("tutorial_done", false), "left before the end, in lesson %d" % _lesson)
		_check(int(save.data["essence"]) == _reward + 100, "no reward: %s" % save.data["essence"])
		_check(run_save.read().is_empty(), "the tutorial was saved as a run")
		_check(int(save.data["runs"]) == 0, "the tutorial counted as a run")
		_app.open_menu()
		_app.act("Loadout")
		_check(_app.current() == "Loadout", "offered twice: %s" % _app.current())
		_finish()
		return true
	var guide: Control = run._tutorial
	if guide.finished() and guide._over_left < 3.0 and _app.current() == "":
		# Pause never leaves, not even over the last words.
		run.pause_requested.emit()
		_check(_app.current() == "Pause" and _app.run == run, "pause at the end left: %s" % _app.current())
		_app.act("@resume")
	if _f == 10:
		# The pause button stops the run; it does not throw the player out.
		run.pause_requested.emit()
		_check(_app.current() == "Pause" and _app.run == run, "pause left the tutorial: %s" % _app.current())
		_app.act("@resume")
		_check(_app.run == run and _app.current() == "", "no way back from pause")
	if _app.current() != "" and _app.current() != "Game" and _f % 30 == 0:
		print("screen ", _app.current())
		_app.back()
	if guide.rewinding:
		if not _was_rewinding:
			_rewinds += 1
		_was_rewinding = true
		return false
	_was_rewinding = false
	var at: int = run.at.x
	if at != _lesson:
		_check(at == _lesson + 1, "skipped a room")
		_lesson = at
		_since = _f
		_check(run._room.locked, "door open before lesson %d" % at)
	if _f - _since > 3000:
		_check(false, "stuck in lesson %s step %d" % [guide.lesson(), guide._step])
		_finish()
		return true
	_play(run, guide, _f - _since)
	return false


func _play(run: Node, guide: Control, age: int) -> void:
	var hero: Node2D = run.hero()
	if not run._room.locked:
		if not guide.finished():
			hero.position = load("res://game/room.gd").entrance(Vector2i.RIGHT) + Vector2(15, 0)
		return
	if age < 20:
		return
	var foes: Array = run.enemies()
	match guide.lesson():
		"move":
			if guide._step == 0:
				hero.position = guide._marker.position
			else:
				for foe: Node2D in foes:
					foe.hp = 0
		"dash":
			# The first bolt is taken on purpose: time has to run back.
			if _rewinds == 0:
				return
			for shot: Node2D in run._enemy_shots:
				if shot.position.distance_to(hero.position) < 34 and not hero.dashing():
					hero.dodge(hero.position.direction_to(shot.position))
		"energy":
			if guide._step == 0 and age % 10 == 0:
				for pickup: Variant in run.loot.pickups:
					if is_instance_valid(pickup):
						hero.position = pickup.position
						break
			elif guide._step == 1:
				run.swap_weapon()
			elif guide._step == 2:
				for foe: Node2D in foes:
					foe.hp = 0
		"chest", "pact":
			var spot: Variant = run._feature.position if guide.lesson() == "chest" else run.pact.spot()
			if guide._step == 0 and spot != null:
				hero.position = spot + Vector2(0, 16)
				if age % 30 == 0:
					run.use()
		"elements":
			if guide._step == 0 and not foes.is_empty():
				hero.position = foes[0].position + Vector2(-70, 0)
				run._controls._tap_left = 0.2
				if age % 60 == 0:
					run.swap_weapon()
		"trial", "boss", "parts", "final":
			# Out of harm's way, and the foes are felled for the hero.
			hero._shield_left = 1.0
			var waits: bool = guide.lesson() == "boss" and guide._attacks < 1
			if not waits and age % 40 == 0:
				for foe: Node2D in foes:
					# The boss lesson is over at the first strike.
					foe.hp = foe.hp - 1.0 if guide.lesson() == "boss" else 0.0
