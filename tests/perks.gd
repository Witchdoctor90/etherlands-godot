extends SceneTree
## Every legendary weapon has a trick of its own, and each trick does something.

var _frame := 0
var _errors := 0
var _app: Node
var _run: Node
var Enemy: GDScript


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _dummy(at: Vector2, health: float) -> Node2D:
	var enemy: Node2D = Enemy.new()
	enemy.setup("slime")
	_run._add_enemy(enemy)
	enemy.position = at
	enemy.full_hp = health
	enemy.hp = health
	enemy.speed = 0
	enemy._spawn_left = 0
	return enemy


func _clear() -> void:
	for enemy: Node2D in _run.enemies().duplicate():
		_run.enemies().erase(enemy)
		enemy.queue_free()
	for shot: Node2D in _run._shots:
		shot.queue_free()
	_run._shots.clear()
	_run.combat.clear()


## What a fixed series of blows leaves behind; with "mine" off the weapon keeps quiet.
func _series(mine: bool, unhurt := false) -> String:
	_clear()
	seed(7)
	_run.random.seed = 7
	_run._time = 100.0
	var hero: Node2D = _run.hero()
	hero.hp = hero.max_hp * (1.0 if unhurt else 0.5)
	hero.energy = 0.0
	hero.position = Vector2(60, 140)
	var far := _dummy(Vector2(240, 140), 100000.0)
	var near := _dummy(Vector2(270, 140), 100000.0)
	var other := _dummy(Vector2(240, 180), 100000.0)
	# One beside the weak foe, one beside the hero.
	var kin := _dummy(Vector2(200, 130), 100000.0)
	var close := _dummy(Vector2(100, 140), 100000.0)
	for i in 14:
		_run._time += 0.2
		_run.combat.strike(far, 100.0, Vector2.ZERO, "", 0.0, "", i == 3, mine)
	# A weak foe, slowed, to be finished off.
	var weak := _dummy(Vector2(200, 100), 1000.0)
	weak.hp = 210.0
	weak.afflict("slow")
	for i in 3:
		_run.combat.strike(weak, 100.0, Vector2.ZERO, "", 0.0, "", false, mine)
	# A blow after the kill shows what the kill left behind.
	var last := _dummy(Vector2(220, 100), 1000.0)
	last.hp = 210.0
	last.afflict("slow")
	for i in 3:
		_run.combat.strike(last, 100.0, Vector2.ZERO, "", 0.0, "", false, mine)
	_run.combat.strike(far, 100.0, Vector2.ZERO, "", 0.0, "", false, mine)
	var state := []
	for enemy: Node2D in [far, near, other, weak, kin, close, last]:
		var marks: Array = enemy.status.active.keys()
		marks.sort()
		state.append([snappedf(enemy.hp, 0.1), marks, enemy.aura, enemy._knockback.round()])
	state.append([snappedf(hero.hp, 0.1), snappedf(hero.energy, 0.1), _run._shots.size()])
	return str(state)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		Enemy = load("res://game/enemy.gd")
		_app.act("@run")
		_run = _app.run
	if _frame < 10:
		return false
	var data: Node = root.get_node("Data")
	var tricks: Dictionary = load("res://game/perks.gd").ALL
	var legends: Array = data.weapons.keys().filter(func(id: String) -> bool: return data.weapons[id]["rarity"] == "legend")
	_check(legends.size() == tricks.size() and legends.all(func(id: String) -> bool: return tricks.has(id)), "one trick a legendary weapon")
	var words := {}
	for id: String in tricks:
		words[tricks[id]] = true
	_check(words.size() == tricks.size(), "no two tricks alike")
	var hero: Node2D = _run.hero()
	hero.crit = -1.0
	for id: String in tricks:
		hero.weapons[hero.slot] = id
		var quiet := _series(false, id == "bl-18")
		var loud := _series(true, id == "bl-18")
		_check(quiet != loud, "%s does something: %s" % [id, tricks[id]])
	print("perks: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true
