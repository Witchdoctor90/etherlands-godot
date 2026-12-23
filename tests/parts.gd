## godot --headless -s tests/parts.gd : bosses of several pieces.
extends SceneTree

const BOSSES := ["kraken", "hydra", "golem", "mech"]

var _f := 0
var _i := 0
var _at := 10
var _app: Node
var _errors := 0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr(BOSSES[_i], ": ", message)


func _parts() -> Array:
	return _app.run._enemies.filter(func(e: Node) -> bool: return "boss" in e)


func _process(_d: float) -> bool:
	_f += 1
	if _f == 4:
		for id: String in load("res://game/hints.gd").TEXT:
			load("res://game/meta.gd").section("hints")[id] = true
	if _f < _at:
		return false
	# A new run for each boss: the last one's rewards are still on the screen.
	if _f == _at:
		_app.stack.clear()
		_app.act("@run")
		return false
	var run: Node = _app.run
	run._hero.max_hp = 1000000.0
	run._hero.hp = run._hero.max_hp
	var step := _f - _at - 1
	if step == 0:
		for enemy: Node in run._enemies.duplicate():
			enemy.queue_free()
		run._enemies.clear()
		run._spawn_boss("boss", BOSSES[_i])
	elif step == 90:
		_check(_parts().is_empty(), "parts before the second phase")
		run._boss.hp = run._boss.max_hp * 0.55
	elif step == 900:
		# The hydra may have called helpers by now; they would take the aim.
		for enemy: Node in run._enemies.duplicate():
			if not enemy.is_boss and not "boss" in enemy:
				run._enemies.erase(enemy)
				enemy.queue_free()
		var spec: Dictionary = load("res://game/part.gd").SPECS[BOSSES[_i]]
		var boss: Node = run._boss
		_check(_parts().size() == spec["count"] and boss.parts == spec["count"], "%d parts rose" % _parts().size())
		if not _parts().is_empty():
			var first: Node2D = _parts()[0]
			var gap: float = first.position.distance_to(boss.position)
			_check(gap > 100.0, "a part stands %d from the boss" % gap)
			# Standing between them, the aim takes the part.
			run._hero.position = boss.position.lerp(first.position, 0.45)
		boss._budget = 100000.0
		boss._cap = 100000.0
		if not boss.guarded():
			var before: float = boss.hp
			boss.hit(10.0, Vector2.ZERO)
			_check(is_equal_approx(before - boss.hp, 0.5), "armour lets through %f of 10" % (before - boss.hp))
	elif step == 903:
		var at: Node2D = run._hero.target
		_check(at != null and "boss" in at, "the aim is on %s" % ("nothing" if not at else at.called()))
		if not _parts().is_empty():
			_parts()[0].hp = 0
	elif step == 910:
		_check(run._boss.parts == _parts().size(), "a broken part still armours")
		run._boss.hp = 0
	elif step == 920:
		_check(run._enemies.is_empty(), "%d left after the boss fell" % run._enemies.size())
		_i += 1
		_at = _f + 20
		if _i == BOSSES.size():
			_i -= 1
			print("parts: errors=%d" % _errors)
			quit(1 if _errors else 0)
	return false
