extends SceneTree
## Every pair of elements does what it says, and knockback differs by weapon.

var _frame := 0
var _errors := 0
var _app: Node
var _run: Node
var Enemy: GDScript
var Reactions: GDScript


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _dummy(at: Vector2, id := "slime") -> Node2D:
	var enemy: Node2D = Enemy.new()
	enemy.setup(id)
	_run._add_enemy(enemy)
	enemy.position = at
	enemy.hp = 100000
	enemy.speed = 0
	enemy._spawn_left = 0
	return enemy


func _clear() -> void:
	for enemy in _run.enemies().duplicate():
		_run.enemies().erase(enemy)
		enemy.queue_free()
	_run.combat.clear()


func _clear_shots() -> void:
	for shot: Node2D in _run._shots:
		shot.queue_free()
	_run._shots.clear()


func _hit(enemy: Node2D, element: String) -> float:
	var before: float = enemy.hp
	_run.combat.strike(enemy, 100.0, Vector2.ZERO, "", 0.0, element)
	return before - enemy.hp


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		Enemy = load("res://game/enemy.gd")
		Reactions = load("res://game/reactions.gd")
		_app.act("@run")
		_run = _app.run
	if _frame < 10:
		return false
	var data: Node = root.get_node("Data")
	var hero: Node2D = _run.hero()
	hero.crit = -1.0
	hero.position = Vector2(100, 140)

	for pair: Array in [["water", "ice", "freeze"], ["water", "storm", "current"], ["fire", "storm", "overload"], ["fire", "ice", "melt"], ["water", "fire", "steam"], ["poison", "fire", "toxic"],
			["ice", "storm", "superconduct"], ["nature", "water", "seed"], ["earth", "fire", "crystal"], ["earth", "ice", "crystal"],
			["earth", "storm", "crystal"], ["earth", "water", "crystal"]]:
		for order: Array in [[pair[0], pair[1]], [pair[1], pair[0]]]:
			_check(Reactions.pair(order[0], order[1]) == pair[2], "%s + %s is %s" % [order[0], order[1], pair[2]])
			_clear()
			var one := _dummy(Vector2(240, 140))
			var plain := _hit(one, order[0])
			_check(one.aura == order[0], "the mark stays: " + order[0])
			var second := _hit(one, order[1])
			_check(one.aura == "" and not one.status.active.has("wet"), "%s spends the mark" % pair[2])
			match pair[2]:
				"freeze":
					_check(one.status.active.has("freeze"), "water and ice freeze")
				"melt":
					_check(second > plain * 1.5, "melt hits harder: %s %s" % [second, plain])
				"overload":
					_check(second > plain * 1.5, "overload adds a blast: %s %s" % [second, plain])
				"current":
					_check(one.status.active.has("shock") and second > plain * 1.2, "current shocks: %s %s" % [second, plain])
				"steam":
					_check(one.status.active.has("slow") and second > plain * 1.3, "steam slows: %s %s" % [second, plain])
				"toxic":
					_check(second > plain * 1.4, "the poison blows up: %s %s" % [second, plain])
				"superconduct":
					_check(one.status.active.has("conduct"), "conduct lowers the defence")
				"seed":
					var before: float = one.hp
					for i in 130:
						_run.combat.step(1.0 / 60.0)
					_check(before - one.hp >= 190, "the seed bursts: %s" % (before - one.hp))
				"crystal":
					_check(hero._shield_left > 0 or _run.combat._crystal_wait > 0, "the crystal shields")

	# Air carries the other element to the ones around, whichever came first.
	for order: Array in [["fire", "air"], ["air", "fire"], ["water", "air"], ["air", "earth"]]:
		_clear()
		var middle := _dummy(Vector2(240, 140))
		var close := _dummy(Vector2(270, 140))
		var away := _dummy(Vector2(400, 140))
		_hit(middle, order[0])
		var close_hp: float = close.hp
		_hit(middle, order[1])
		var carried: String = order[1] if order[0] == "air" else order[0]
		_check(absf(close_hp - close.hp - 60.0) < 0.5 and close.aura == carried and away.hp == 100000 and middle.aura == "", "swirl of %s: %s, %s" % [order, close_hp - close.hp, close.aura])

	_melee(data, hero)

	# Every magic weapon with a cast attacks and reaches an enemy.
	var tried := {}
	for id: String in data.weapons:
		var cast: String = data.weapons[id]["cast"]
		if cast == "" or tried.has(cast):
			continue
		tried[cast] = true
		_clear()
		_clear_shots()
		hero.equip(id)
		hero.position = Vector2(100, 140)
		hero.aim = Vector2.RIGHT
		var near_by := cast == "ring" or cast == "satellites"
		var foe := _dummy(Vector2(128, 140) if near_by else Vector2(155, 140))
		_run._room.water.clear()
		hero.target = foe
		_run.combat.fire(hero, 20.0)
		for i in 240:
			_run.combat.step(1.0 / 60.0)
			for shot: Node2D in _run._shots.duplicate():
				if not shot.step(1.0 / 60.0, _run.enemies(), _run._room.inner().grow(10), _run.combat.on_hit):
					_run._shots.erase(shot)
					shot.queue_free()
		_check(foe.hp < 100000, "cast %s reaches: %s" % [cast, foe.hp])
	_check(tried.size() == data.casts.size(), "every cast has a weapon: %d of %d" % [tried.size(), data.casts.size()])

	# The tornado drags enemies in; a meteor with the other hand then spreads fire over them.
	_clear()
	hero.position = Vector2(100, 140)
	hero.weapons[0] = ""
	hero.weapons[1] = ""
	hero.slot = 0
	hero.equip("st-14")
	hero.give("st-04")
	hero.switch_weapon()
	var centre := _dummy(Vector2(220, 140))
	var side := _dummy(Vector2(265, 140))
	hero.target = centre
	_run.combat.fire(hero, 4.0)
	hero._shot_left = 5.0
	for i in 40:
		_run.combat.step(1.0 / 60.0)
		for enemy: Node2D in _run.enemies():
			enemy.step(1.0 / 60.0, hero)
	_check(side.position.distance_to(centre.position) < 30, "the tornado pulls: %s" % side.position.distance_to(centre.position))
	hero.switch_weapon()
	_check(hero.weapon["id"] == "st-04" and hero._shot_left < 0.2 and hero.wait_of(1 - hero.slot) > 4.0, "the other hand is ready: %s" % hero._shot_left)
	hero.switch_weapon()
	_check(hero._shot_left > 4.0, "the tornado still waits")
	hero.switch_weapon()
	var side_hp: float = side.hp
	_run.combat.fire(hero, 48.0)
	for i in 60:
		_run.combat.step(1.0 / 60.0)
	_check(side_hp - side.hp > 48.0, "the meteor swirls over the pulled ones: %s" % (side_hp - side.hp))

	# A circle weapon strikes the moment it is taken up, then rests longer than usual.
	_clear()
	hero.weapons[0] = ""
	hero.weapons[1] = ""
	hero.slot = 0
	hero.equip("st-04")
	hero.give("bl-02")
	hero.waits[0] = 0.0
	hero.energy = hero.max_energy
	var near_foe := _dummy(hero.position + Vector2(40, 0))
	hero.target = near_foe
	var energy_before: float = hero.energy
	_run.swap_weapon()
	_check(hero.weapon["id"] == "st-04" and hero.energy < energy_before and hero._shot_left > 1.2 / hero.weapon["rate"], "the circle opens at once: %s" % hero._shot_left)
	_run.swap_weapon()
	energy_before = hero.energy
	_run.swap_weapon()
	_check(hero.energy == energy_before, "no second free strike while it rests")

	# The current runs on to wet enemies near by, and only to them.
	_clear()
	var first := _dummy(Vector2(240, 140))
	var near := _dummy(Vector2(290, 140))
	var dry := _dummy(Vector2(240, 180))
	var far := _dummy(Vector2(400, 140))
	for enemy: Node2D in [first, near, far]:
		_hit(enemy, "water")
	var near_hp: float = near.hp
	var dry_hp: float = dry.hp
	var far_hp: float = far.hp
	_hit(first, "storm")
	_check(near.hp < near_hp and near.aura == "" and dry.hp == dry_hp and far.hp == far_hp and far.aura == "water", "the current takes the wet ones near")

	# Blows give health back only so fast, however wide they are; food is not held back.
	hero.lifesteal = 0.05
	hero._drain = hero.DRAIN_STORE
	hero.hp = hero.max_hp * 0.3
	for i in 60:
		hero.drain(20.0, "lifesteal")
		hero._drain = minf(hero._drain + hero.DRAIN_PACE / 60.0, hero.DRAIN_STORE)
	var gained: float = hero.hp / hero.max_hp - 0.3
	_check(gained > 0.05 and gained < 0.09, "a second of lifesteal gives back a little: %s" % gained)
	hero.heal(hero.max_hp * 0.3, "found")
	_check(hero.hp > hero.max_hp * 0.6 and _run.stats()["healed"].has("found"), "food heals in full and is counted")
	hero.lifesteal = 0.0
	hero.hp = hero.max_hp

	# The fire mark burns a little while it lasts, and does not add to a real burn.
	for burning: bool in [false, true]:
		_clear()
		var lit := _dummy(Vector2(240, 140))
		_hit(lit, "fire")
		if burning:
			lit.afflict("burn")
		var from: float = lit.hp
		for i in 60:
			lit._step_status(1.0 / 60.0)
		var expected := 6.0 if burning else 2.0
		_check(absf(from - lit.hp - expected) < 0.2, "fire over a second: %s, not %s" % [from - lit.hp, expected])

	# A heavy blow breaks a frozen enemy, a light one does not.
	for knock: float in [1.0, 9.0]:
		_clear()
		var iced := _dummy(Vector2(240, 140))
		iced.afflict("freeze")
		var from: float = iced.hp
		_run.combat.strike(iced, 100.0, Vector2.RIGHT * Reactions.force(knock))
		var broke: bool = knock >= 5
		_check((from - iced.hp >= 240) == broke and iced.status.active.has("freeze") != broke, "shatter at knockback %s: %s" % [knock, from - iced.hp])

	# Water in the room wets whoever stands by it.
	_clear()
	var wader := _dummy(Vector2(240, 140))
	_run._room.water.assign([Rect2(246, 130, 16, 16)])
	_run.combat.step(0.1)
	_check(wader.aura == "water" and wader.status.active.has("wet"), "the water wets")
	_clear()
	var dry_one := _dummy(Vector2(120, 140))
	_run.combat.step(0.1)
	_check(dry_one.aura == "", "dry away from the water")
	_run._room.water.clear()
	var pools := 0
	for seed in 40:
		var room: Node2D = load("res://game/room.gd").new()
		room.setup([], seed, data.biomes["cave"], false, {}, [] as Array[Vector2i])
		pools += 1 if not room.water.is_empty() else 0
		room.free()
	_check(pools > 10, "rooms of the caves hold water: %d of 40" % pools)

	# A water shot splashes the ones around.
	_clear()
	var hit_one := _dummy(Vector2(240, 140))
	var beside := _dummy(Vector2(262, 140))
	var apart := _dummy(Vector2(330, 140))
	_run.combat._splash(hit_one, "water", 100.0)
	_check(beside.aura == "water" and beside.hp < 100000 and apart.hp == 100000 and apart.aura == "", "water splashes around")

	# The elements without a partner act alone.
	_clear()
	var weak := _dummy(Vector2(240, 140))
	weak.full_hp = 1000.0
	weak.hp = 200.0
	_check(_hit(weak, "shadow") > 130, "shadow finishes the weak")
	_clear()
	var one_of := _dummy(Vector2(240, 140))
	var other := _dummy(Vector2(270, 140))
	var was: float = other.hp
	_hit(one_of, "plasma")
	_check(absf(was - other.hp - 50.0) < 0.5, "plasma arcs: %s" % (was - other.hp))

	# The other lone elements each do something of their own.
	_clear()
	var runed := _dummy(Vector2(240, 140))
	var rune_side := _dummy(Vector2(270, 140))
	was = rune_side.hp
	for i in 3:
		_hit(runed, "arcane")
	_check(was - rune_side.hp > 100.0, "the third rune detonates")
	_clear()
	var doomed := _dummy(Vector2(240, 140))
	var gory := _dummy(Vector2(270, 140))
	doomed.hp = 1.0
	was = gory.hp
	_hit(doomed, "blood")
	_check(was - gory.hp > 100.0 and gory.status.active.has("bleed"), "blood bursts")

	# One enemy reacts once a second.
	_clear()
	var busy := _dummy(Vector2(240, 140))
	_hit(busy, "water")
	_hit(busy, "ice")
	_hit(busy, "water")
	_hit(busy, "ice")
	_check(busy.aura == "water", "no second reaction at once")

	# A boss is slowed rather than frozen.
	_clear()
	var boss: Node2D = load("res://game/boss.gd").new()
	boss.setup_boss(data.bosses.keys()[0], 100000, 1.0)
	_run._add_enemy(boss)
	boss.position = Vector2(260, 140)
	boss._spawn_left = 0
	_hit(boss, "water")
	_hit(boss, "ice")
	_check(boss.status.active.has("slow") and not boss.status.active.has("freeze"), "a boss only slows")

	# Knockback: a submachine gun barely moves an enemy, a shotgun throws it.
	_clear()
	var pushed := _dummy(Vector2(240, 140))
	var shoves := {}
	for id: String in ["gun-smg", "gun-pistol", "gun-shotgun"]:
		var knock: float = data.weapon(id)["knock"]
		pushed._knockback = Vector2.ZERO
		_run.combat.strike(pushed, 1.0, Vector2.RIGHT * Reactions.force(knock))
		shoves[id] = pushed._knockback.length()
	_check(shoves["gun-smg"] < 50 and shoves["gun-pistol"] > shoves["gun-smg"] * 1.8 and shoves["gun-shotgun"] > 200, "knockback by weapon: %s" % shoves)
	_run.combat.strike(pushed, 1.0, Vector2.RIGHT * Reactions.force(1))
	_check(pushed._knockback.length() > 200, "a light hit keeps the heavy shove")

	# Weapons: each of the four elements can be found on an early weapon.
	var common := {}
	for id: String in data.weapons:
		if data.weapons[id]["rarity"] == "common":
			common[data.weapons[id]["element"]] = true
		_check(not (data.weapons[id]["element"] == "ice" and data.weapon(id)["status"] == "freeze"), "ice alone does not freeze: " + id)
	for element: String in ["water", "ice", "storm", "fire", "air"]:
		_check(common.has(element), "a common weapon of " + element)
	print("reactions: errors=%d" % _errors)
	quit(_errors)
	return true


## Runs what is in the air for a few seconds.
func _fly(seconds: float) -> void:
	for i in int(seconds * 60):
		_run.combat.step(1.0 / 60.0)
		for shot: Node2D in _run._shots.duplicate():
			if not shot.step(1.0 / 60.0, _run.enemies(), _run._room.inner().grow(10), _run.combat.on_hit):
				_run._shots.erase(shot)
				shot.queue_free()


## The three hits of a combo, the finisher of each class and every projection.
func _melee(data: Node, hero: Node2D) -> void:
	_run._room.water.clear()
	_clear()
	hero.equip("nm-01")
	hero.position = Vector2(100, 140)
	var hits: Array = []
	for i in 400:
		if hero.step(1.0 / 60.0, Vector2.ZERO, [], true):
			hits.append(hero.combo)
	_check(hits.slice(0, 7) == [0, 1, 2, 0, 1, 2, 0], "a held button chains three hits: %s" % [hits.slice(0, 7)])
	for i in 120:
		hero.step(1.0 / 60.0, Vector2.ZERO, [], false)
	hero.step(1.0 / 60.0, Vector2.ZERO, [], true)
	_check(hero.combo == 0, "a pause starts the combo over")
	hero.dodge(Vector2.RIGHT)
	hero._shot_left = 0.0
	_check(hero.step(1.0 / 60.0, Vector2.RIGHT, [], true) and hero.dash_strike and hero.combo == 0, "a blade strikes out of a dash")
	for i in 90:
		hero.step(1.0 / 60.0, Vector2.ZERO, [], false)

	var classes := {}
	var slashes := {}
	for id: String in data.weapons:
		var row: Dictionary = data.weapons[id]
		if data.weapon(id)["kind"] != "melee":
			_check(row["slash"] == "", "only blades throw: " + id)
			continue
		_check((row["rarity"] == "common") == (row["slash"] == ""), "rare blades throw, common ones do not: " + id)
		if not classes.has(row["template"]):
			classes[row["template"]] = id
		if row["slash"] != "" and not slashes.has(row["slash"]):
			slashes[row["slash"]] = id
	_check(classes.size() == 6 and slashes.size() == data.slashes.size(), "classes %d, projections %d" % [classes.size(), slashes.size()])

	_shapes(data, hero)
	for template: String in classes:
		_clear()
		_clear_shots()
		hero.equip(classes[template])
		hero.position = Vector2(100, 140)
		hero.aim = Vector2.RIGHT
		var foe := _dummy(Vector2(132, 140))
		hero.target = foe
		hero.combo = 2
		hero.dash_strike = false
		_run.combat.fire(hero, 20.0)
		_check(foe.hp < 100000, "finisher of %s reaches: %s" % [template, foe.hp])

	for slash: String in slashes:
		_clear()
		_clear_shots()
		hero.equip(slashes[slash])
		hero.position = Vector2(100, 140)
		hero.aim = Vector2.RIGHT
		# Beyond the blade, so only what is thrown can reach it.
		var far := 96.0 if slash in ["chain", "claws"] else 150.0
		if slash in ["rift", "sky"]:
			far = 130.0
		var foe := _dummy(Vector2(100 + far, 140))
		hero.target = foe
		hero.combo = 2
		hero.dash_strike = false
		hero.energy = hero.max_energy
		_run.combat.fire(hero, 20.0)
		_check(is_equal_approx(hero.max_energy - hero.energy, hero.weapon["slash_energy"] * hero.energy_scale) and hero.energy < hero.max_energy, "%s costs energy once: %s" % [slash, hero.max_energy - hero.energy])
		_fly(1.5)
		_check(foe.hp < 100000, "projection %s reaches: %s" % [slash, foe.hp])
		if slash == "hook":
			_check(hero.position.x > 160, "the hook pulls the hero in: %s" % hero.position)
		_clear()
		_clear_shots()
		hero.position = Vector2(100, 140)
		foe = _dummy(Vector2(100 + far, 140))
		hero.target = foe
		hero.energy = 0.0
		_run.combat.fire(hero, 20.0)
		_fly(1.5)
		_check(foe.hp == 100000, "no energy, no %s: %s" % [slash, foe.hp])
	hero.energy = hero.max_energy
	_clear()
	_clear_shots()
	_cuts(hero)
	_orbs()
	_guns(root.get_node("Data"), hero)
	_boons(hero)


## Areas differ by weapon, only fast blades combo, and rare ones throw with every hit.
func _shapes(data: Node, hero: Node2D) -> void:
	var shapes: GDScript = load("res://game/shapes.gd")
	var kinds := {}
	for id: String in data.weapons:
		var weapon: Dictionary = data.weapon(id)
		if weapon["kind"] != "melee":
			_check(not weapon["combo"], "only blades combo: " + id)
			continue
		var shape: Dictionary = shapes.of(weapon)
		kinds[shape["shape"]] = true
		_check(shapes.hits(shape, Vector2.RIGHT, Vector2(shape["reach"] - 2, 0), 4.0), "the far edge wounds: " + id)
		_check(not shapes.hits(shape, Vector2.RIGHT, Vector2(shape["reach"] + 8, 0), 4.0), "nothing past the edge: " + id)
		_check(not shape["shape"] == "band" or shape["size"] < shape["reach"], "a band has an empty middle: " + id)
		_check(weapon["combo"] == (weapon["rate"] >= 2.0), "combo goes with speed: %s %s" % [id, weapon["rate"]])
	_check(kinds.size() == 4, "four kinds of area: %s" % [kinds.keys()])
	var line: Dictionary = shapes.of(data.weapon("nm-03"))
	_check(not shapes.hits(line, Vector2.RIGHT, Vector2(30, 24), 5.0), "a thrust is narrow")
	_check(shapes.hits(shapes.of(data.weapon("nm-02")), Vector2.RIGHT, Vector2(10, 30), 5.0), "an axe is wide")
	# A foe that clings to the hero is never out of harm: the handle reaches it.
	for id: String in data.weapons:
		if data.weapon(id)["kind"] == "melee":
			var area: Dictionary = shapes.of(data.weapon(id))
			for near: float in [0.5, 6.0, 12.0, 20.0, 30.0]:
				_check(near > area["reach"] or shapes.hits(area, Vector2.RIGHT, Vector2(near, 0), 6.0) or shapes.inside(area, Vector2.RIGHT, Vector2(near, 0), 6.0),
					"%s harms a foe %d away" % [id, near])

	_clear()
	hero.equip("nm-03")
	hero.position = Vector2(100, 140)
	var hits: Array = []
	for i in 300:
		if hero.step(1.0 / 60.0, Vector2.ZERO, [], true):
			hits.append(hero.combo)
	_check(hits.size() > 2 and hits.max() == 0, "a spear has no combo: %s" % [hits])
	for i in 90:
		hero.step(1.0 / 60.0, Vector2.ZERO, [], false)

	hero.equip("bl-05")
	hero.aim = Vector2.RIGHT
	for hit in 3:
		_clear_shots()
		hero.combo = hit
		hero.dash_strike = false
		hero.energy = hero.max_energy
		_run.combat.fire(hero, 10.0)
		_check(_run._shots.size() > 0 and hero.energy < hero.max_energy, "a rare blade throws on hit %d" % hit)
	_clear_shots()


## A swing cuts only so many enemy shots.
func _cuts(hero: Node2D) -> void:
	_clear()
	_clear_shots()
	hero.equip("nm-01")
	hero.position = Vector2(100, 140)
	hero.aim = Vector2.RIGHT
	for shot: Node2D in _run._enemy_shots:
		shot.queue_free()
	_run._enemy_shots.clear()
	for i in 6:
		var shot: Node2D = load("res://game/projectile.gd").new()
		shot.setup("proj-b-void-fly", Vector2.LEFT, 0.0, 1.0)
		shot.position = Vector2(120, 134)
		_run._world.add_child(shot)
		_run._enemy_shots.append(shot)
	hero.combo = 0
	hero.dash_strike = false
	_run.combat.fire(hero, 1.0)
	_run.combat.step(0.05)
	var cuts: int = _run.combat.melee.CUTS
	_check(_run._enemy_shots.size() == 6 - cuts, "one swing cuts %d shots: %d left" % [cuts, _run._enemy_shots.size()])
	for shot: Node2D in _run._enemy_shots:
		shot.queue_free()
	_run._enemy_shots.clear()


## A boss sheds energy as it loses health.
func _orbs() -> void:
	var boss: Node2D = load("res://game/boss.gd").new()
	boss.setup_boss("mini-dungeon", 1000.0, 1.0)
	var shed := [0]
	boss.shed.connect(func(_from: Node2D) -> void: shed[0] += 1)
	for i in 40:
		boss._budget = 1000.0
		boss.hit(25.0, Vector2.ZERO)
	_check(shed[0] == 10, "a mini boss sheds ten orbs before it falls: %d" % shed[0])
	boss.free()


## Each kind of gun behaves in its own way.
func _guns(data: Node, hero: Node2D) -> void:
	_clear()
	_clear_shots()
	hero.position = Vector2(100, 140)
	for case: Array in [["gun-new-01", 2], ["gun-new-06", 3]]:
		hero.equip("gun-pistol")
		hero.equip(case[0])
		hero._shot_left = 0.0
		var shots := 0
		# One tap: the volley finishes by itself and then the gun rests.
		for i in 36:
			if hero.step(1.0 / 60.0, Vector2.ZERO, [], i == 0):
				shots += 1
		_check(shots == case[1], "%s fires %d at a tap: %d" % [case[0], case[1], shots])
	hero.equip("sf-12")
	hero._shot_left = 0.0
	var early := 0
	var late := 0
	for i in 180:
		if hero.step(1.0 / 60.0, Vector2.ZERO, [], true):
			early += 1 if i < 60 else 0
			late += 1 if i >= 120 else 0
	_check(late >= early * 1.8, "the minigun spins up: %d then %d" % [early, late])
	_check(hero._smoke.visible, "and smokes at full speed")
	for i in 90:
		hero.step(1.0 / 60.0, Vector2.ZERO, [], false)
	_check(hero._spin == 0.0, "and winds down")
	hero.aim = Vector2.RIGHT
	for id: String in ["gun-new-01", "gun-new-02", "gun-new-03", "gun-new-04", "gun-new-05", "gun-new-06", "sf-24"]:
		_clear()
		_clear_shots()
		hero.equip(id)
		var foe := _dummy(Vector2(160, 140))
		_run.combat.fire(hero, 20.0)
		_fly(0.5)
		_check(foe.hp < 100000, "%s reaches: %s" % [data.weapons[id]["name"], foe.hp])
	_check(data.weapon("sf-24")["kind"] == "sonic", "the emitter is a sound gun")
	_clear()
	_clear_shots()


## The powers that change a fight.
func _boons(hero: Node2D) -> void:
	_clear()
	_clear_shots()
	hero.position = Vector2(100, 140)
	var far := _dummy(Vector2(240, 140))
	var near := _dummy(Vector2(125, 140))
	var plain := _hit(near, "")
	_run.boons.append("pointblank")
	_check(is_equal_approx(_hit(near, ""), plain * 1.35) and is_equal_approx(_hit(far, ""), plain), "point blank only up close")
	_run.boons.erase("pointblank")
	_hit(far, "fire")
	far.react_wait = 0.0
	var melt := _hit(far, "ice")
	_run.boons.append_array(["catalyst", "lasting"])
	far.react_wait = 0.0
	_hit(far, "fire")
	_check(far.aura_left > Reactions.AURA_TIME * 1.5, "the mark lasts longer")
	far.react_wait = 0.0
	_check(is_equal_approx(_hit(far, "ice"), melt * 1.4), "catalyst")
	_clear()
	_run.boons.append("static")
	var crossed := _dummy(Vector2(100, 140))
	hero._cooldown = 0.0
	hero.dodge(Vector2.RIGHT)
	_run._static_dash()
	_run._static_dash()
	_check(is_equal_approx(100000 - crossed.hp, _run.STATIC_DAMAGE * hero.strength() * _run.damage_bonus), "the dash shocks once: %s" % (100000 - crossed.hp))
	_batch_two(hero)
	_batch_three(hero)
	_bosses(hero)
	_run.boons.clear()
	_clear()


func _batch_two(hero: Node2D) -> void:
	_clear()
	_clear_shots()
	_run.boons.clear()
	hero.position = Vector2(60, 140)
	hero.ambush_left = 0.0
	var near := _dummy(Vector2(85, 140))
	var far := _dummy(Vector2(260, 140))
	var plain := _hit(near, "")
	_run.boons.append("longshot")
	_check(is_equal_approx(_hit(near, ""), plain) and is_equal_approx(_hit(far, ""), plain * 1.4), "long shot grows with distance")
	_run.boons.assign(["ambush"])
	hero.ambush_left = 1.0
	_check(is_equal_approx(_hit(near, ""), plain * 1.3), "ambush after a dash")
	hero.ambush_left = 0.0
	_check(is_equal_approx(_hit(near, ""), plain), "ambush wears off")
	_run.boons.assign(["overflow"])
	hero.energy = 10.0
	_hit(far, "fire")
	far.react_wait = 0.0
	_hit(far, "ice")
	_check(is_equal_approx(hero.energy, 13.0), "a reaction gives energy back: %s" % hero.energy)
	_run.boons.assign(["splinters"])
	var doomed := _dummy(Vector2(130, 140))
	doomed.hp = 1
	var bullet: Node2D = load("res://game/projectile.gd").new()
	bullet.setup("bullet", Vector2.RIGHT, 200.0, 10.0)
	bullet.position = Vector2(125, 134)
	bullet.set_meta("bullet", true)
	_run.combat.on_hit(bullet, doomed)
	_check(_run._shots.size() == 3, "a killing shot splits: %d" % _run._shots.size())
	bullet.free()
	_clear()
	_clear_shots()
	_run.boons.assign(["ember"])
	hero._cooldown = 0.0
	hero.dodge(Vector2.RIGHT)
	_run._ember_trail()
	hero.position += Vector2(30, 0)
	_run._ember_trail()
	_check(_run.combat._zones.size() == 2, "the dash leaves fire: %d" % _run.combat._zones.size())
	_run.boons.assign(["parry"])
	hero.equip("nm-01")
	hero.combo = 0
	hero.dash_strike = false
	_run.combat.fire(hero, 1.0)
	_check(_run.combat.melee.cuts == _run.combat.melee.CUTS + 2, "parry master cuts two more")


func _batch_three(hero: Node2D) -> void:
	_clear()
	_clear_shots()
	_run.boons.clear()
	hero.position = Vector2(60, 140)
	hero.hp = hero.max_hp
	var foe := _dummy(Vector2(200, 140))
	var beside := _dummy(Vector2(230, 140))
	var plain := _hit(foe, "")
	_run.boons.assign(["frostbite"])
	foe.afflict("freeze")
	_check(is_equal_approx(_hit(foe, ""), plain * 1.5), "frostbite on the frozen")
	foe.status.active.erase("freeze")
	_run.boons.assign(["laststand"])
	hero.hp = hero.max_hp * 0.2
	_check(is_equal_approx(_hit(foe, ""), plain * 1.4), "last stand when low")
	hero.hp = hero.max_hp
	_check(is_equal_approx(_hit(foe, ""), plain), "no last stand when well")
	_run.boons.assign(["contagion"])
	_hit(foe, "fire")
	foe.react_wait = 0.0
	_hit(foe, "ice")
	_check(beside.aura == "ice", "a reaction marks the neighbour: '%s'" % beside.aura)
	_run.boons.assign(["aegis"])
	hero.aegis = true
	hero._hurt_left = 0.0
	hero._shield_left = 0.0
	hero._dodge_left = -1.0
	hero.hurt(5.0)
	_check(is_equal_approx(hero.hp, hero.max_hp) and not hero.aegis, "aegis swallows a hit")
	_run.boons.assign(["thorns"])
	beside.position = hero.position + Vector2(30, 0)
	var before: float = beside.hp
	hero._hurt_left = 0.0
	hero._block_wait = 1.0
	hero.hurt(5.0)
	_run._thorns()
	_check(beside.hp < before, "thorns strike back")
	hero.hp = hero.max_hp
	_run.boons.assign(["return"])
	_clear_shots()
	var theirs: Node2D = load("res://game/projectile.gd").new()
	theirs.setup("proj-b-void-fly", Vector2.LEFT, 100.0, 1.0)
	theirs.position = hero.position + Vector2(15, -6)
	_run._world.add_child(theirs)
	_run._enemy_shots.append(theirs)
	_run.parry(hero.position, Vector2.RIGHT, 40.0, PI)
	_check(_run._shots.size() == 1 and _run._shots[0].velocity.x > 0, "a cut shot flies back: %d" % _run._shots.size())
	_clear_shots()
	_clear()
	_run.boons.clear()
	hero.equip("nm-01")
	var edge := _dummy(hero.position + Vector2(hero.weapon["reach"] * 1.15 + 6.0, 0))
	hero.aim = Vector2.RIGHT
	_run.combat.melee._strike_area(_run.combat, hero, _run.combat.melee._shape(_run.combat, hero), Vector2.RIGHT, 10.0, 0.0)
	var missed: bool = edge.hp == 100000
	_run.boons.assign(["widearc"])
	_run.combat.melee._strike_area(_run.combat, hero, _run.combat.melee._shape(_run.combat, hero), Vector2.RIGHT, 10.0, 0.0)
	_check(missed and edge.hp < 100000, "wide arc reaches farther")


## Warnings strike only inside their shape, and a boss changes and pulls.
func _bosses(hero: Node2D) -> void:
	_clear()
	_run.boons.clear()
	var shape: Node2D = load("res://game/telegraph.gd").new()
	shape.position = Vector2(200, 140)
	shape.radius = 50.0
	_check(shape.contains(Vector2(230, 140)) and not shape.contains(Vector2(260, 140)), "circle")
	shape.kind = "ring"
	shape.inner = 20.0
	_check(not shape.contains(Vector2(205, 140)) and shape.contains(Vector2(230, 140)), "ring has a safe middle")
	shape.kind = "cone"
	_check(shape.contains(Vector2(230, 140)) and not shape.contains(Vector2(170, 140)), "cone points one way")
	shape.kind = "line"
	_check(shape.contains(Vector2(300, 148)) and not shape.contains(Vector2(300, 170)), "line")
	shape.free()

	var boss: Node2D = load("res://game/boss.gd").new()
	boss.setup_boss("ent", 1000.0, 1.0)
	_run._add_enemy(boss)
	var shapes := []
	boss.tell.connect(func(data: Dictionary) -> void: shapes.append(data["kind"]))
	boss.position = Vector2(300, 140)
	boss._spawn_left = 0
	boss.seen = true
	_check(not boss._change_phase(false), "a whole boss stays in the first phase")
	boss.hp = 600.0
	_check(boss._change_phase(false) and boss.phase == 2 and boss.guarded(), "second phase under two thirds, shielded")
	boss.hp = 200.0
	boss._waves.clear()
	_check(boss._change_phase(true) and boss.phase == 3 and "pull" in boss._moves, "third phase pulls")
	hero.position = Vector2(150, 140)
	hero.hp = hero.max_hp
	for move in ["rain", "wave", "pull"]:
		shapes.clear()
		boss._waves.clear()
		boss._moves = PackedStringArray([move])
		boss._act(hero, false)
		var dragged := false
		var steps := 0
		while not boss._waves.is_empty() and steps < 600:
			boss.step(1.0 / 60, hero)
			dragged = dragged or hero.drag.x > 0
			hero.drag = Vector2.ZERO
			steps += 1
		_check(steps < 600 and not shapes.is_empty(), "%s plays out: %s" % [move, shapes])
		if move == "pull":
			_check(dragged and boss.position.distance_to(hero.position) < 24 and is_equal_approx(boss._sprite.position.y, boss.ground),
				"pull drags, then the boss lands on the hero: %s" % boss.position)
	for trap: Node2D in _run.traps:
		trap.queue_free()
	_run.traps.clear()
	_run.add_tell({"kind": "circle", "position": Vector2(100, 100)})
	_run._on_phase(boss, 2)
	_check(_run._tells.is_empty() and not _run.traps.is_empty(), "a new phase clears the floor and raises traps: %d" % _run.traps.size())
	_cunning(hero)
	_aimed_blows(hero)
	_deeper(hero)
	_signatures(hero)
	_minis_and_elites(hero)
	_depth(hero)
	hero.hp = hero.max_hp
	_clear()


## A boss looks where the hero is and where it is going; the closing edge bites without pause.
func _cunning(hero: Node2D) -> void:
	_clear()
	var boss: Node2D = load("res://game/boss.gd").new()
	boss.setup_boss("knight", 1000.0, 1.0)
	_run._add_enemy(boss)
	boss._spawn_left = 0
	boss.position = Vector2(240, 140)
	boss._moves = PackedStringArray(["paws", "aimed", "roots"])
	var near := {}
	var far := {}
	for i in 60:
		for place: Array in [[Vector2(270, 140), near], [Vector2(440, 140), far]]:
			hero.position = place[0]
			boss._used.clear()
			var move: String = boss._choose(hero)
			place[1][move] = place[1].get(move, 0) + 1
	_check(near.get("paws", 0) > 40 and not far.has("paws"), "it claws only at one who is near: %s, %s" % [near, far])
	boss._used = {"paws": 0}
	hero.position = Vector2(280, 140)
	_check(boss._choose(hero) != "paws", "never the same move twice running")
	hero.position = Vector2(240, 200)
	boss._heading = Vector2(80, 0)
	_check(boss.ahead(hero, 0.5).is_equal_approx(Vector2(280, 200)), "it sees where the hero runs")
	boss._heading = Vector2(8000, 0)
	_check(_run._room.inner().has_point(boss.ahead(hero, 1.0)), "but never past the wall")
	_clear()
	var edge: Node2D = load("res://game/telegraph.gd").new()
	for pair: Array in [["kind", "shrink"], ["position", Vector2(240, 135)], ["radius", 100.0], ["inner", 100.0], ["harm", 0.1], ["fill", INF]]:
		edge.set(pair[0], pair[1])
	hero._shield_left = 0.0
	for inside in [true, false]:
		hero.position = Vector2(240, 140) if inside else Vector2(400, 140)
		hero.hp = hero.max_hp
		# The moment of safety after a blow does not help.
		hero._hurt_left = 5.0
		for i in 120:
			edge.step(1.0 / 60.0, hero)
		var lost: float = 1.0 - hero.hp / hero.max_hp
		_check(is_equal_approx(lost, 0.0) if inside else absf(lost - 0.2) < 0.01, "two seconds, inside %s: %s lost" % [inside, lost])
	hero._hurt_left = 0.0
	hero.hp = hero.max_hp
	edge.free()
	_clear()
	# Nothing points at a chest that cannot be opened: for want of a key, or while the doors are shut.
	var chest: Node2D = _run._large("it-chest-magic", Vector2(330, 110))
	_run._chests.append([chest, "magic", "locked"])
	var barred: bool = _run._room.locked
	var waves: int = _run._waves_left
	_run._waves_left = 0
	hero.position = Vector2(100, 200)
	for state: Array in [[0, false, false], [1, false, true], [1, true, false]]:
		_run.keys = state[0]
		_run._room.locked = state[1]
		_run._update_focus()
		_check(chest.get_meta(&"beacon").calm == state[2] and _run.marked().has(chest) == state[2], "chest with %d keys, doors shut %s" % [state[0], state[1]])
	_run._room.locked = barred
	_run._waves_left = waves
	_run.keys = 0
	_run._chests.pop_back()
	chest.free()


## Every blow falls where the hero is or where it is running to, and one that cannot reach is not struck.
func _aimed_blows(hero: Node2D) -> void:
	var data: Node = root.get_node("Data")
	var script: GDScript = load("res://game/boss.gd")
	for move: String in ["rain", "smash", "paws", "halves", "cross", "snare", "snipe", "roots", "tentacles", "shards", "spit", "scythe", "pounce", "hops", "lunge", "ram"]:
		_clear()
		var boss: Node2D = script.new()
		boss.setup_boss("knight", 1000.0, 1.0)
		_run._add_enemy(boss)
		boss._spawn_left = 0
		boss.seen = true
		boss.planned = false
		boss.position = Vector2(240, 140)
		boss._moves = PackedStringArray([move])
		# The frames in which something is struck, and those in which it is struck at the hero.
		var blows := {}
		var struck := {}
		var now := [0]
		boss.tell.connect(func(shape: Dictionary) -> void:
			if shape["kind"] in ["cover", "puddle", "wave"]:
				return
			var tell: Node2D = load("res://game/telegraph.gd").new()
			for key: String in shape:
				tell.set(key, shape[key])
			# A snare is empty in its middle, and that is where the hero is; the whirl after a lunge is round the boss.
			var struck_at := [hero.position]
			for early: float in [0.3, 0.45, 0.6, 0.75, 0.9]:
				struck_at.append(boss.ahead(hero, early * shape["fill"]))
				struck_at.append(boss.ahead(hero, early))
			var on: bool = struck_at.any(func(spot: Vector2) -> bool: return tell.position.distance_to(spot) < 12.0 if shape["kind"] == "ring" else tell.contains(spot))
			tell.free()
			if move == "lunge" and shape["kind"] == "circle":
				return
			blows[now[0]] = true
			if on:
				struck[now[0]] = true)
		boss._act(hero, false)
		while not boss._waves.is_empty() and now[0] < 900:
			# The hero circles close by all the while.
			hero.position = boss.position + Vector2.from_angle(now[0] * 0.02) * 60.0
			hero.hp = hero.max_hp
			boss.step(1.0 / 60, hero)
			hero.drag = Vector2.ZERO
			now[0] += 1
		_check(blows.size() >= 2 and blows.size() == struck.size(), "%s: %d of %d blows fall on the hero" % [move, struck.size(), blows.size()])
	_clear()
	for id: String in data.bosses:
		for column: String in ["moves", "moves2", "moves3"]:
			var moves := String(data.bosses[id][column])
			if moves == "":
				continue
			for away in [20, 60, 110, 170, 260, 380]:
				var fit := Array(moves.split("|")).filter(func(entry: String) -> bool:
					var reach: Array = script.REACHES.get(entry.get_slice(":", 0), [0, 420])
					return entry != "summon" and away >= reach[0] and away <= reach[1])
				_check(fit.size() >= 2, "%s %s: %s at %d away" % [id, column, fit, away])
	# One who walks out from under the claws is not clawed at any longer.
	var bear: Node2D = script.new()
	bear.setup_boss("bear", 1000.0, 1.0)
	_run._add_enemy(bear)
	bear._spawn_left = 0
	bear.position = Vector2(100, 140)
	hero.position = Vector2(150, 140)
	bear._moves = PackedStringArray(["paws", "rain"])
	bear._next = "paws"
	bear._act(hero, false)
	hero.position = Vector2(400, 140)
	for i in 15:
		bear.step(1.0 / 60, hero)
	_check(bear._waves.is_empty() and bear._timer > 0, "it gives up a blow that cannot land")
	_clear()


## Every floor makes a boss quicker, heavier and denser.
func _deeper(hero: Node2D) -> void:
	var script: GDScript = load("res://game/boss.gd")
	var last := [0.0, 0.0, 0, 0.0]
	for floors in [0, 2, 4]:
		var boss: Node2D = script.new()
		boss.setup_boss("knight", 1000.0, 1.0)
		boss.deepen(floors)
		boss._moves = PackedStringArray(["rain"])
		boss._act(hero, false)
		var warned: float = 1.0 / boss.hastened({"kind": "circle", "fill": 1.0})["fill"]
		var now := [boss.tempo, boss.damage, boss._waves.size(), warned]
		for i in 4:
			_check(now[i] > last[i], "floor %d is harder than the one before: %s, %s" % [floors + 1, now, last])
		last = now
		boss.free()


## Each boss of the first floor plays its own moves and lays its own arena.
func _signatures(hero: Node2D) -> void:
	var data: Node = root.get_node("Data")
	for id: String in data.bosses.keys().filter(func(boss_id: String) -> bool: return data.bosses[boss_id]["kind"] == "boss"):
		for form in [1, 2, 3]:
			var sheets: Dictionary = load("res://game/boss.gd").sheets(id, form)
			for animation: String in ["idle", "move", "atk", "shoot", "ult"]:
				_check(sheets.has(animation), "%s: form %d has no %s" % [id, form, animation])
		for column: String in ["moves", "moves2", "moves3"]:
			for move: String in String(data.bosses[id][column]).split("|"):
				_clear()
				var boss: Node2D = load("res://game/boss.gd").new()
				boss.setup_boss(id, 1000.0, 1.0)
				_run._add_enemy(boss)
				var shapes := []
				boss.tell.connect(func(shape: Dictionary) -> void: shapes.append(shape["kind"]))
				boss.tell.connect(_run.add_tell)
				var shots := [0]
				boss.shoot.connect(func(_a, _b, _c, _d, _e, _f) -> void: shots[0] += 1)
				boss.position = Vector2(300, 140)
				boss._spawn_left = 0
				boss.seen = true
				boss.planned = false
				boss._moves = PackedStringArray([move])
				hero.position = Vector2(150, 140)
				hero.hp = hero.max_hp
				boss._act(hero, column == "moves3")
				var steps := 0
				while not boss._waves.is_empty() and steps < 900:
					boss.step(1.0 / 60, hero)
					_run._step_tells(1.0 / 60)
					hero.drag = Vector2.ZERO
					steps += 1
				_check(steps < 900, "%s %s ends" % [id, move])
				if not move in ["ring", "aimed", "charge", "summon"]:
					_check(not shapes.is_empty() or shots[0] > 0, "%s %s does something" % [id, move])
					_check(is_equal_approx(boss._sprite.position.y, boss.ground), "%s %s ends on the ground" % [id, move])
		_run._clear_tells()
		var other: Node2D = load("res://game/boss.gd").new()
		other.setup_boss(id, 1000.0, 1.0)
		_run._add_enemy(other)
		var arena := []
		other.tell.connect(func(shape: Dictionary) -> void: arena.append(shape["kind"]))
		var before: int = _run._room._blocks.size()
		other.tell.connect(_run.add_tell)
		other.shoot.connect(func(_a, _b, _c, _d, _e, _f) -> void: arena.append("shot"))
		other.summon.connect(func(_a, _b) -> void: arena.append("summon"))
		other.position = Vector2(300, 140)
		other.hp = 500.0
		other._change_phase(false)
		other.phase = 2
		other._ambient = 0.0
		other._room_blows(0.1, hero)
		if id != "ent":
			_check(not arena.is_empty(), "%s changes its room: %s" % [id, arena])
		for i in 700:
			_run._step_tells(1.0 / 60)
		_run._clear_tells()
		_check(_run._room._blocks.size() == before, "%s leaves no block behind" % id)
	for still: bool in [true, false]:
		var curse: Node2D = load("res://game/telegraph.gd").new()
		curse.kind = "curse"
		curse.still = still
		curse.fill = 0.1
		hero._hurt_left = 0.0
		hero.hp = hero.max_hp
		hero.velocity = Vector2.ZERO
		curse.step(0.2, hero)
		_check((hero.hp < hero.max_hp) == still, "a curse judges standing still: %s" % still)
		curse.free()
	var pool: Node2D = load("res://game/telegraph.gd").new()
	pool.kind = "puddle"
	pool.position = hero.position
	pool.fill = INF
	hero._slow_left = 0.0
	_check(pool.step(0.1, hero) and hero._slow_left > 0 and hero._slow_left < 0.2, "a puddle slows while stood in")
	pool.free()
	hero.hp = hero.max_hp
	_clear()


func _minis_and_elites(hero: Node2D) -> void:
	var data: Node = root.get_node("Data")
	for id: String in data.bosses.keys().filter(func(boss_id: String) -> bool: return data.bosses[boss_id]["kind"] == "mini"):
		for move: String in String(data.bosses[id]["moves"]).split("|"):
			_clear()
			var boss: Node2D = load("res://game/boss.gd").new()
			boss.setup_boss(id, 1000.0, 1.0)
			_run._add_enemy(boss)
			var did := [0]
			boss.tell.connect(_run.add_tell)
			boss.tell.connect(func(_shape: Dictionary) -> void: did[0] += 1)
			boss.shoot.connect(func(_a, _b, _c, _d, _e, _f) -> void: did[0] += 1)
			boss.summon.connect(func(_a, _b) -> void: did[0] += 1)
			boss.position = Vector2(300, 140)
			boss._spawn_left = 0
			boss.seen = true
			boss.planned = false
			boss._moves = PackedStringArray([move])
			hero.position = Vector2(150, 140)
			hero.hp = hero.max_hp
			boss._act(hero, false)
			var steps := 0
			while not boss._waves.is_empty() and steps < 900:
				boss.step(1.0 / 60, hero)
				_run._step_tells(1.0 / 60)
				hero.drag = Vector2.ZERO
				steps += 1
			_check(steps < 900 and (did[0] > 0 or move == "charge"), "%s %s plays" % [id, move])
			_run._clear_tells()
	_clear()
	var script: GDScript = load("res://game/enemy.gd")
	var guard: Node2D = script.new()
	guard.setup("slime")
	var plain: float = guard.hp
	guard.make_elite("shield")
	_run._add_enemy(guard)
	_check(guard.full_hp > plain * 2, "an elite is tougher")
	var before: float = guard.hp
	guard.hit(guard.shield * 0.5, Vector2.ZERO)
	_check(guard.hp == before, "a shield soaks the blow")
	guard.hit(guard.shield + 5.0, Vector2.ZERO)
	_check(guard.shield <= 0 and is_equal_approx(guard.hp, before - 5.0), "a broken shield lets the rest through")
	var swift: Node2D = script.new()
	swift.setup("bat")
	swift.make_elite("swift")
	_run._add_enemy(swift)
	_check(swift._row["cooldown"] < data.enemies["bat"]["cooldown"], "a swift elite does not change its whole kind")
	var medic: Node2D = script.new()
	medic.setup("slime")
	medic.make_elite("medic")
	_run._add_enemy(medic)
	medic._spawn_left = 0
	medic.position = Vector2(200, 140)
	swift.position = Vector2(220, 140)
	swift.hp = swift.full_hp * 0.5
	medic.mend_wait = 0.0
	_run._step_medics(0.1)
	_check(swift.hp > swift.full_hp * 0.5, "a medic mends its neighbours")
	_clear()


## Perfect dodge, the dash shot, combo rewards, slams into walls and the elite's power.
func _depth(hero: Node2D) -> void:
	_clear()
	hero.position = Vector2(150, 140)
	hero._cooldown = 0.0
	hero._hurt_left = 0.0
	hero._perfect_wait = 0.0
	hero.energy = 0.0
	hero.hp = hero.max_hp
	hero.dodge(Vector2.RIGHT)
	hero.hurt(10.0)
	_check(hero.hp == hero.max_hp and hero.energy > 0 and _run._slowmo > 0, "a late dash is a perfect dodge")
	var energy: float = hero.energy
	hero.hurt(10.0)
	_check(hero.energy == energy, "one perfect dodge at a time")
	_run._slowmo = 0.0
	hero._dodge_left = -1.0
	_run.combo = _run.COMBO_STEP
	var coins: float = _run.coins
	_run._reward_combo()
	_check(_run.coins == coins + 2, "the fifth kill of a combo pays")
	var script: GDScript = load("res://game/enemy.gd")
	var foe: Node2D = script.new()
	foe.setup("slime")
	_run._add_enemy(foe)
	foe._spawn_left = 0
	foe.slammed = Vector2(20, 20)
	var before: float = foe.hp
	_run._step_slams()
	_check(foe.hp < before and foe.slammed == Vector2.INF, "a slam into a wall hurts once")
	_clear()
	_cover(hero)


func _cover(hero: Node2D) -> void:
	var cover: RefCounted = _run.cover
	var cell := Vector2i(8, 8)
	var centre := (Vector2(cell) + Vector2(0.5, 0.5)) * 16
	for spot: Vector2i in cover.pieces.keys():
		cover._remove(spot)
	hero.position = centre + Vector2(-60, 0)
	cover.place(cell, false)
	cover.hit(centre, cover.pieces[cell]["full"] * 0.5)
	_check(cover.pieces[cell]["worn"] == 1 and cover.pieces[cell]["node"].texture != load("res://scripts/sprite_library.gd").frame(cover.pieces[cell]["node"].get_meta(&"looks")), "a damaged crate cracks")
	cover.hit(centre, cover.pieces[cell]["full"])
	_check(not cover.pieces.has(cell) and not _run._room.blocked(centre), "a worn out crate breaks")
	var foe: Node2D = _dummy(centre + Vector2(60, 0))
	cover.place(cell, true)
	cover.hit(centre, 1.0, Vector2.RIGHT)
	_check(cover.rolling.size() == 1 and not cover.pieces.has(cell), "a shot barrel rolls")
	var hp: float = foe.hp
	for i in 60:
		cover.step(1.0 / 60)
	_check(cover.rolling.is_empty() and foe.hp < hp, "a rolling barrel blows up on a foe")
	_clear()
	cover.place(cell, true)
	cover.hit_area(centre, 8.0, 1.0)
	_check(cover.pieces[cell]["fuse"] > 0, "a blast only lights a barrel")
	cover._remove(cell)
	_pits(hero)
	_architecture()


## Rooms are furnished on purpose: every word of a scene is a picture, both halves are lit alike,
## barrels stand by cover, and the hall of a spirit can be walked from any door.
func _architecture() -> void:
	var decor: GDScript = load("res://game/decor.gd")
	var room_script: GDScript = load("res://game/room.gd")
	var sanctum: GDScript = load("res://game/sanctum.gd")
	var biomes: Dictionary = root.get_node("Data").biomes
	for place: String in biomes:
		_check(decor.SCENES.has(place), "scenes of " + place)
		for scene: Dictionary in decor.SCENES[place]:
			for key: String in scene:
				if key != "wild":
					for word: String in " ".join(scene[key] if scene[key] is Array else [scene[key]]).split(" "):
						_check(word == "_" or decor.sprite(place, word) != "", "%s knows %s" % [place, word])
	var layouts: GDScript = load("res://game/layouts.gd")
	for i in 200:
		var plan: Dictionary = layouts.build(layouts.FIGHT[i % layouts.FIGHT.size()], i)
		for cell: Vector2i in plan["barrels"]:
			_check(not cell in plan["pits"], "no barrel over a hole")
	for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		for id: String in sanctum.LOOKS:
			var room: Node2D = room_script.new()
			room.setup([way], 3, sanctum.ground(biomes["cave"]))
			_run.add_child(room)
			_check(room.torches.is_empty() and room.decor.is_empty(), "nothing of the place outside comes into the hall")
			var hall: Node2D = sanctum.new()
			room.add_child(hall)
			var before: Array = _run._world.get_children()
			hall.build(_run, room, id)
			var path: PackedVector2Array = room._paths.get_point_path(Vector2i((room_script.entrance(way) / 16).floor()), Vector2i(14, 12))
			_check(path.size() > 1, "%s is reached from %s" % [id, way])
			for node: Node in _run._world.get_children():
				if not node in before:
					node.free()
			room.free()


func _pits(hero: Node2D) -> void:
	var layouts: GDScript = load("res://game/layouts.gd")
	var dug := 0
	var sound := true
	for seed_value in 200:
		var plan: Dictionary = layouts.build(layouts.FIGHT[seed_value % layouts.FIGHT.size()], seed_value)
		var solid := {}
		for kind: String in ["walls", "crates", "barrels"]:
			for cell: Vector2i in plan[kind]:
				solid[cell] = true
		for cell: Vector2i in plan["pits"]:
			sound = sound and not solid.has(cell) and not layouts.CLEAR.any(func(rect: Rect2i) -> bool: return rect.has_point(cell))
			solid[cell] = true
		dug += 1 if not plan["pits"].is_empty() else 0
		var reached := {Vector2i(14, 2): true}
		var queue: Array[Vector2i] = [Vector2i(14, 2)]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var next := cell + step
				if next.x >= 1 and next.y >= 1 and next.x <= 28 and next.y <= 16 and not solid.has(next) and not reached.has(next):
					reached[next] = true
					queue.append(next)
		sound = sound and reached.size() == 28 * 16 - solid.size()
	_check(sound and dug > 20, "pits leave every room walkable: %d of 200 have some" % dug)
	_clear()
	var room: Node2D = _run._room
	var cell := Vector2i(10, 6)
	var centre := (Vector2(cell) + Vector2(0.5, 0.5)) * 16
	room.pits[cell] = true
	hero.position = centre + Vector2(-80, 0)
	var foe: Node2D = load("res://game/enemy.gd").new()
	foe.setup("slime")
	_run._add_enemy(foe)
	foe.position = centre + Vector2(-12, 0)
	foe._spawn_left = 0
	foe.footing = foe.position
	# Its own hop, away from the pit, must not decide the outcome.
	foe.speed = 0
	# Nor may a crate or a wall of the room as drawn stand in the way.
	foe.collision_mask = 0
	foe.hit(1.0, Vector2.RIGHT * 2.0)
	for i in 20:
		foe.step(1.0 / 60, hero)
		if foe.fell != Vector2.INF:
			break
	_check(foe.fell != Vector2.INF and not room.pit(foe.position), "a shove sends a foe into a pit")
	_run._step_falls()
	_check(foe.hp <= 0, "a foe that falls is gone")
	room.pits.erase(cell)
	_clear()
	_havens(hero)
	var library: GDScript = load("res://scripts/sprite_library.gd")
	var drawn := true
	for x in 3:
		for y in 2:
			room.pits[cell + Vector2i(x, y)] = true
	for spot: Vector2i in room.pits:
		drawn = drawn and library.has(room.pit_tile(spot))
	_check(drawn and room.pit_tile(cell) == "tile-pit-c-nw" and room.pit_tile(cell + Vector2i(1, 1)) == "tile-pit-s", "a hole is pieced from the pit tiles")
	for x in 3:
		for y in 2:
			room.pits.erase(cell + Vector2i(x, y))
	_strikes()


func _strikes() -> void:
	var strikes: GDScript = load("res://game/strikes.gd")
	var data: Node = root.get_node("Data")
	var missing := []
	for id: String in data.bosses:
		var style: Array = strikes.look(strikes.style_of(id))
		if style.is_empty() or not style.all(func(sprite: String) -> bool: return load("res://scripts/sprite_library.gd").has(sprite)):
			missing.append(id)
	_check(missing.is_empty(), "every boss has the look of its blow: %s" % str(missing))
	for kind: String in ["circle", "cone", "line", "ring"]:
		var before: int = _run._world.get_child_count()
		_run.add_tell({"kind": kind, "position": Vector2(240, 140), "radius": 60.0, "inner": 30.0, "length": 120.0, "fill": 0.01, "damage": 0.0, "style": "bear"})
		_run._step_tells(0.05)
		_check(_run._world.get_child_count() > before + 2, "a %s strikes with something to see" % kind)
	_clear()


## A wave takes the whole room but the circles rolled for it, wherever it was cast.
func _havens(hero: Node2D) -> void:
	var script: GDScript = load("res://game/telegraph.gd")
	var dice := RandomNumberGenerator.new()
	for seed_value in 200:
		dice.seed = seed_value
		var places: Array = script.roll_havens(dice)
		var floor_rect: Rect2 = script.FLOOR
		_check(places.size() == 4 and places.all(func(at: Vector2) -> bool: return floor_rect.has_point(at)), "havens on the floor: %d" % seed_value)
		var inside: Array = script.roll_havens(dice, 120.0)
		_check(inside.all(func(at: Vector2) -> bool: return at.distance_to(script.CENTRE) + script.HAVEN <= 120.0), "havens inside the closed ring: %d" % seed_value)
	dice.seed = 7
	var havens: Array[Vector2] = script.roll_havens(dice)
	for source: Vector2 in [Vector2(240, 135), Vector2(40, 40), Vector2(430, 250)]:
		for spot: Vector2 in [havens[0], havens[1], havens[2], havens[3], Vector2(240, 135)]:
			var shape: Node2D = script.new()
			shape.kind = "wave"
			shape.havens = havens
			shape.position = source
			shape.radius = 600.0
			shape.damage = 1.0
			hero.position = spot
			hero.hp = hero.max_hp
			hero._hurt_left = 0.0
			hero._shield_left = 0.0
			hero.block_time = 0.0
			for i in 700:
				if not shape.step(1.0 / 60, hero):
					break
			var safe: bool = shape.sheltered(spot)
			if safe or spot.distance_to(source) > 10:
				_check((hero.hp == hero.max_hp) == safe, "wave from %s at %s: hp %s" % [source, spot, hero.hp])
			shape.free()
