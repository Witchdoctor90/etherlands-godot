extends SceneTree
## Every weapon, enemy, ability and talent does something in a real room.

# Loaded at run time: these scripts need the autoloads to compile.
var Enemy: GDScript
var Combat: GDScript

var _frame := 0
var _errors := 0
var _app: Node
var _run: Node
var _cases: Array = []
var _case := -1
var _left := 0
var _dummy: Node2D
var _hurt := false


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	var data: Node = root.get_node("Data")
	if _frame == 5:
		Enemy = load("res://game/enemy.gd")
		Combat = load("res://game/combat.gd")
		_app.act("@run")
		_run = _app.run
		for id: String in data.weapons:
			_cases.append(["weapon", id])
		for id: String in data.enemies:
			_cases.append(["enemy", id])
		for id: String in data.bosses:
			_cases.append(["boss", id])
		for id: String in data.abilities:
			_cases.append(["ability", id])
	if _frame < 10:
		return false
	var hero: Node2D = _run.hero()
	if _left > 0:
		_left -= 1
		# Keep the hero alive: a death would end the run and every later case.
		_hurt = _hurt or hero.hp < hero.max_hp
		hero.hp = hero.max_hp
		if _left == 0:
			_verify(data)
		return false
	_case += 1
	if _case == _cases.size():
		_finish(data)
		return true
	_start(data)
	return false


func _start(data: Node) -> void:
	var kind: String = _cases[_case][0]
	var id: String = _cases[_case][1]
	var hero: Node2D = _run.hero()
	for enemy in _run.enemies().duplicate():
		_run.enemies().erase(enemy)
		enemy.queue_free()
	_run.combat.clear()
	_run._clear_tells()
	hero.position = Vector2(200, 140)
	hero.hp = hero.max_hp
	hero.energy = hero.max_energy
	hero.ability_wait = 0
	hero.equip("gun-pistol")
	_hurt = false
	_dummy = Enemy.new()
	_left = 150
	if kind == "boss":
		_dummy = load("res://game/boss.gd").new()
		hero.weapon["reach"] = 0
		_dummy.setup_boss(id, 100000, 1.0)
		_dummy.position = hero.position + Vector2(90, 0)
		_left = 500
		_dummy.tell.connect(_run.add_tell)
	elif kind == "enemy":
		_dummy.setup(id)
		# The hero holds fire: knockback would hide what the enemy can do.
		hero.weapon["reach"] = 0
		_dummy.position = hero.position + Vector2(70, 0)
		# Keeps the hero's weapon from killing the enemy before it acts.
		_dummy.hp = 100000
		# The deliberate miss of the first shot would eat half of the time given.
		_dummy.warned = true
		_left = 400
	else:
		_dummy.setup("slime")
		_dummy.hp = 100000
		_dummy.speed = 0
		_dummy.position = hero.position + Vector2(24, 0)
		if kind == "weapon":
			hero.equip(id)
			if hero.weapon["kind"] == "melee":
				# A band is empty in the middle: the dummy stands where the blow lands.
				var shape: Dictionary = load("res://game/shapes.gd").of(hero.weapon)
				if shape["shape"] == "band":
					_dummy.position = hero.position + Vector2(shape["reach"] - shape["size"] * 0.5, 0)
		else:
			hero.ability = data.abilities[id]
			hero.equip("nm-01")
			_dummy.position = hero.position + Vector2(48, 0)
	_run._add_enemy(_dummy)
	# Weapons only attack while the button is down.
	_run._controls.held = kind == "weapon"
	if kind == "ability":
		_left = 90
		_dummy._spawn_left = 0.001
		for i in 2:
			_dummy.step(0.01, hero)
		hero.aim = Vector2.RIGHT
		hero.target = _dummy
		_run.use_ability()


func _verify(data: Node) -> void:
	var kind: String = _cases[_case][0]
	var id: String = _cases[_case][1]
	var hero: Node2D = _run.hero()
	if kind == "boss":
		_check(_hurt, "boss %s never hurt the hero" % id)
		# Below a third of health it must still act without errors.
		_dummy.hp = _dummy.max_hp * 0.2
		for i in 200:
			_dummy.step(1.0 / 60, hero)
	elif kind == "enemy":
		var behaviour: String = data.enemies[id]["behaviour"]
		var acted: bool = _hurt or behaviour == "summon" and _run.enemies().size() > 1
		_check(acted, "enemy %s (%s) never hurt the hero" % [id, behaviour])
	else:
		_check(_dummy.hp < 100000, "%s %s did no damage" % [kind, id])


func _finish(data: Node) -> void:
	for chance in [0.05, 0.25]:
		var step: float = Combat.crit_step(chance)
		var tries := 1
		var hits := 0
		var random := RandomNumberGenerator.new()
		random.seed = 7
		for i in 200000:
			if random.randf() < step * tries:
				hits += 1
				tries = 1
			else:
				tries += 1
		_check(absf(hits / 200000.0 - chance) < 0.004, "crit rate %s gives %s" % [chance, hits / 200000.0])

	var stats := func(hero: Node) -> Array:
		return [hero.armor, hero.max_hp, hero.speed, hero.greed, hero.power, hero.rate_bonus, hero.crit, hero.lifesteal,
			hero.cooldown_cut, hero.max_energy, hero.energy_regen, hero.regen, hero.magnet, hero.block_time]
	for id: String in data.items:
		var before: Array = stats.call(_run.hero())
		_run.loot.apply(id)
		if data.items[id]["kind"] in ["equip", "relic"]:
			# A second block item can be weaker than the first.
			_check(before != stats.call(_run.hero()) or data.items[id]["effect"] in ["block", "cooldown"], "item %s changes nothing" % id)
			_check(_run.loot.describe(id) != "", "item %s has no description" % id)

	var trap_script: GDScript = load("res://game/trap.gd")
	var subject: Node2D = _run.hero()
	for id: String in data.traps:
		var trap: Node2D = trap_script.new()
		trap.setup(_run, id, Vector2(200, 140), 0.0)
		subject.block_time = 0.0
		subject._shield_left = 0.0
		var hurt := false
		var shots: int = _run.combat.enemy_shots.size() if "enemy_shots" in _run.combat else -1
		for i in 400:
			subject.position = trap.position
			subject.hp = subject.max_hp
			subject._hurt_left = 0.0
			trap.step(1.0 / 60)
			hurt = hurt or subject.hp < subject.max_hp
		if data.traps[id]["mode"] in ["cycle", "always", "move", "snap"] and data.traps[id]["damage"] > 0:
			_check(hurt, "trap %s never hurt the hero" % id)
		trap.free()
	for kind in ["heal", "curse", "gamble"]:
		_run.coins = 100
		subject.hp = subject.max_hp * 0.5
		_run._add_shrine(kind)
		_run._use_shrine(_run.cells[_run.at])
		_check(_run._shrine == null, "shrine %s was not used up" % kind)
	var services: GDScript = load("res://game/services.gd")
	_check(services.SPIRIT_OFFERS.size() == 5, "five spirits make offers")

	var save: Node = root.get_node("SaveGame")
	var talents: GDScript = load("res://game/talents.gd")
	save.data["talents"] = {}
	save.data["xp"] = 0
	save.data["mastery"] = {}
	_check(not talents.learn("knight", "vitality"), "no points without mastery")
	# Level 19: the full level bonus the checks below count on.
	save.data["xp"] = 250 * 190
	save.data["mastery"] = {"knight": 3}
	_check(talents.points("knight") == 10, "three ranks give 10 points, got %d" % talents.points("knight"))
	save.data["mastery"] = {"knight": 5}
	_check(not talents.learn("knight", "plating"), "branches are learnt in order")
	for id in ["vitality", "plating", "block", "fortress", "edge", "rage", "crit", "warlord"]:
		_check(talents.learn("knight", id), "learn " + id)
	_check(talents.total("knight", "hp") > 0.17 and talents.total("knight", "damage") > 0.12, "talents add up")
	_app.open_menu()
	_app.act("@run")
	var hero: Node2D = _app.run.hero()
	_check(hero.max_hp == 56 and hero.armor == 20 and hero.power > 1.2, "hero gets talents: %s %s %s" % [hero.max_hp, hero.armor, hero.power])
	hero.hurt(50)
	_check(hero.hp == hero.max_hp, "block takes the first hit")
	hero._hurt_left = 0
	hero.hurt(60)
	_check(is_equal_approx(hero.max_hp - hero.hp, 50.0), "armor reduces damage")
	# A full hero survives any one blow; a press during the dash cooldown is not lost.
	hero._hurt_left = 0
	hero.block_time = 0.0
	hero.hp = hero.max_hp
	hero.hurt(100000)
	_check(hero.hp == 1.0, "last chance leaves 1 hp, got %s" % hero.hp)
	hero._hurt_left = 0
	hero.hurt(100000)
	_check(hero.hp == 0.0, "no second last chance when low")
	hero.hp = hero.max_hp
	hero._cooldown = 0.05
	hero.dodge(Vector2.RIGHT)
	for i in 6:
		hero.step(1.0 / 60, Vector2.ZERO, [])
	_check(hero._dodge_left > 0, "dodge pressed early is remembered")
	# Two shooters attack at a time; the third waits; a sliver of health is finished off.
	for enemy in _app.run.enemies().duplicate():
		_app.run.enemies().erase(enemy)
		enemy.free()
	var archers: Array = []
	for i in 4:
		var archer: Node2D = Enemy.new()
		archer.setup("skel-archer")
		archer.position = hero.position + Vector2(60 + i * 10, 0)
		_app.run._add_enemy(archer)
		archer._spawn_left = 0.0
		archer._timer = 0.4
		archer._think(0.01, hero)
		archers.append(archer)
	_check(archers[0].busy() and archers[1].busy() and archers[2].busy() and not archers[3].busy(), "only three shooters attack at once")
	archers[0].hit(archers[0].full_hp * 0.98, Vector2.ZERO)
	_check(archers[0].hp == 0.0, "a sliver of health is finished off")
	# Nothing opens in a fight; after it the chest opens at a touch.
	var run: Node = _app.run
	# The blows above ended this run; take it up again.
	run._done = false
	run._add_shrine("heal")
	hero.position = run._shrine.position
	run._update_focus()
	_check(run.fighting() and run._focus.is_empty(), "no action in a fight")
	for enemy in run.enemies().duplicate():
		run.enemies().erase(enemy)
		enemy.free()
	run._update_focus()
	_check(run._focus.get("kind") == "shrine", "the shrine can be used after the fight")
	run.cells[run.at]["reward"] = run._fill_reward("fight")
	run._place_reward(run.cells[run.at]["reward"]["spot"])
	hero.position = run._reward.position
	run._step_reward(1.0)
	_check(run._reward == null and not run.cells[run.at].has("reward"), "the reward chest opens at a touch")
	for seed_value in 30:
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_value
		var map: Dictionary = load("res://game/floor_gen.gd").generate(dice, 1 + seed_value % 2, seed_value % 4 == 0)
		for cell: Vector2i in map:
			for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				# The mystic's room alone keeps a single way in.
				var other: Vector2i = cell + direction
				if map[cell]["type"] in ["mystic", "oracle"] or (map.has(other) and map[other]["type"] in ["mystic", "oracle"]):
					continue
				_check(map[cell]["doors"].has(direction) == map.has(other), "a door wherever rooms touch")
			_check(not map[cell]["type"] in ["mystic", "oracle"] or map[cell]["doors"].size() == 1, "one way to the mystic")
	save.data["talents"] = {}
	save.data["xp"] = 0
	save.data["mastery"] = {}
	save.save()
	print("systems: cases=%d errors=%d" % [_cases.size(), _errors])
	quit(1 if _errors else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_errors += 1
		printerr("FAILED: " + what)
