extends SceneTree
## Every hero's second ability opens with mastery and does its own work.

var _frame := 0
var _errors := 0
var _app: Node
var _case := 0
var _left := 0
var _dummy: Node2D
var _shot: Node2D
const HEROES := ["knight", "mage", "archer", "rogue", "priest", "engineer"]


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
	var Variants: GDScript = load("res://game/variants.gd")
	if _frame == 3:
		var meta: GDScript = load("res://game/meta.gd")
		for id in load("res://game/hints.gd").TEXT:
			meta.section("hints")[id] = true
		for hero: String in HEROES:
			_check(Variants.ALL.has(hero), "a second form for " + hero)
			_check(not Variants.open(hero) and not Variants.toggle(hero), "closed without mastery: " + hero)
			save.data["mastery"][hero] = Variants.OPENS_AT
			_check(Variants.toggle(hero) and Variants.on(hero), "switched on: " + hero)
			_check(Variants.ability(hero, data.abilities[hero])["name"] == Variants.ALL[hero]["name"], "replaces the first: " + hero)
			_check(Variants.toggle(hero) and not Variants.on(hero), "and back: " + hero)
			Variants.toggle(hero)
		save.data["hero"] = HEROES[0]
		_app.act("@run")
		_left = 40
	if _frame < 4:
		return false
	_left -= 1
	if _left == 10:
		var run: Node = _app.run
		var hero: Node2D = run.hero()
		# The first of them went into the run by itself; the rest are handed over.
		if _case > 0:
			hero.ability = Variants.ability(HEROES[_case], data.abilities[HEROES[_case]])
		hero.hp = hero.max_hp * 0.5
		hero.energy = hero.max_energy
		hero.ability_wait = 0.0
		hero.position = Vector2(200, 140)
		hero.aim = Vector2.RIGHT
		for enemy: Node2D in run.enemies().duplicate():
			run.enemies().erase(enemy)
			enemy.queue_free()
		run.combat.clear()
		_dummy = load("res://game/enemy.gd").new()
		_dummy.setup("slime")
		run._add_enemy(_dummy)
		_dummy.position = Vector2(232, 140)
		_dummy.full_hp = 100000.0
		_dummy.hp = 100000.0
		_dummy.speed = 0
		_dummy._spawn_left = 0
		hero.target = _dummy
		_check(hero.ability["name"] == Variants.ALL[HEROES[_case]]["name"], "goes into the run: " + HEROES[_case])
		run.use_ability()
	if _left == 0:
		var run: Node = _app.run
		var hero: Node2D = run.hero()
		var id: String = HEROES[_case]
		_check(_dummy.hp < 100000.0, "%s hurts: %s" % [id, _dummy.hp])
		if id == "priest":
			_check(hero.hp > hero.max_hp * 0.5, "the sanctuary mends")
		if id == "rogue":
			_check(hero.position.x < 170, "the rogue leapt back: %s" % hero.position)
		_case += 1
		_left = 90
		if _case == HEROES.size():
			print("variants: errors=%d" % _errors)
			quit(1 if _errors else 0)
			return true
	return false
