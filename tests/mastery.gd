extends SceneTree
## Weapon mastery: earned by felling foes, then every tenth attack is the special.

var _frame := 0
var _errors := 0
var _app: Node
var _left := {}
var _kinds: Array = []
var _at := 0
var _foe: Node
var _before := 0.0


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
	var data: Node = root.get_node("Data")
	var Mastery: GDScript = load("res://game/mastery.gd")
	if _frame == 3:
		save.data["intro_seen"] = true
		save.data["tutorial_seen"] = true
		save.data.erase("stats")
		_check(not Mastery.mastered("blade") and Mastery.progress("pistol") == "", "nothing yet")
		for i in Mastery.NEEDED - 1:
			_check(not Mastery.credit("blade"), "not before its time")
		_check(Mastery.credit("blade") and Mastery.mastered("blade") and not Mastery.credit("blade"), "told once")
		for kind: String in Mastery.KINDS:
			save.data["stats"]["type_" + kind] = Mastery.NEEDED
		_kinds = Mastery.KINDS.keys()
		_app.act("@run")
		return false
	if _frame < 40:
		return false
	var run: Node = _app.run
	var kind: String = _kinds[_at]
	var hero: Node2D = run.hero()
	if _frame % 120 == 0:
		var id: String = data.weapons.keys().filter(func(w: String) -> bool: return data.weapons[w]["template"] == kind)[0]
		hero.give(id)
		_check(hero.weapon["template"] == kind, "%s in hand" % kind)
		run._spawn_wave()
		_foe = run._enemies[-1]
		for enemy: Node in run._enemies:
			enemy.position = hero.position + Vector2(30, 0)
			enemy.hp = 5000.0
			enemy.status.active.clear()
	elif _frame % 120 == 119 and _foe != null:
		for enemy: Node in run._enemies:
			enemy.position = hero.position + Vector2(30, 0)
		var total := func() -> float: return run._enemies.reduce(func(sum: float, e: Node) -> float: return sum + e.hp, 0.0)
		_before = total.call()
		hero.charge = Mastery.EVERY - 1
		Mastery.attacked(run.combat, hero, 10.0)
		_check(hero.charge == 0 and total.call() < _before, "%s: the special strikes (%s -> %s)" % [kind, _before, total.call()])
		for enemy: Node in run._enemies:
			enemy.hp = 0
		_at += 1
		if _at == _kinds.size():
			print("mastery: errors=%d" % _errors)
			quit(1 if _errors > 0 else 0)
	hero.hp = hero.max_hp
	return false
