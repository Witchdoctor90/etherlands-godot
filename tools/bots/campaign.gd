extends SceneTree
## A player of flesh and blood, roughly: begins on an empty save, runs, falls, spends what was earned
## and goes down again until the first victory. It sees a danger only after a while, misses some, and
## has a way of fighting and of spending. Prints one line of JSON a run.
## godot --headless --fixed-fps 60 --path . -s tools/bots/campaign.gd
## SKILL novice|average|good|expert, STYLE close|far|mixed, SHOP arms|health|smith, GROW health|damage|even|none,
## GUARD 1 begins every run at the guard, armed like one who has come that far (HP, ARMOR, ARMS a|b).
## HERO knight, RUNS most runs, START none|half|full (upgrades to begin with), SEED, KEEP 1 to go on after a win.

var Room: GDScript
var Altar: GDScript
var Talents: GDScript
## Seconds until a danger is seen, the share of dangers seen at all, how often a dash saves, seconds between two decisions.
const SKILLS := {"novice": [0.42, 0.62, 0.35, 0.22], "average": [0.32, 0.78, 0.6, 0.16], "good": [0.24, 0.9, 0.85, 0.11],
	"expert": [0.19, 0.97, 0.95, 0.07]}
const LOOK := [0.12, 0.3, 0.5]
const RANKS := {"common": 0, "rare": 1, "epic": 2, "legend": 3}

var _app: Node
var _save: Node
var _dice := RandomNumberGenerator.new()
var _skill: Array
var _style := "mixed"
var _shop := "arms"
var _grow := "even"
var _runs := 0
var _most := 25
var _frame := 0
var _run_frames := 0
## What has been noticed: object id -> the frame from which it is minded, INF if overlooked.
var _minded := {}
var _next_choice := 0
var _heading := Vector2.ZERO
var _skip := {}
var _turn := 1.0
var _room_frames := 0
var _last_room := []
var _floor_taken := {}
var _floor_time := {}
var _was_taken := 0.0
var _boss_time := 0.0
var _boss_seen := {}
var _spent := {}
var _idle := 0
## What each part of the last fight has cost, in shares of the health, and the seconds it took.
var _parts := {}


func _env(name: String, otherwise: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else otherwise


func _initialize() -> void:
	Room = load("res://game/room.gd")
	Altar = load("res://game/altar.gd")
	Talents = load("res://game/talents.gd")
	_dice.seed = int(_env("SEED", "1"))
	seed(int(_env("SEED", "1")))
	_skill = SKILLS[_env("SKILL", "average")]
	_style = _env("STYLE", "mixed")
	_shop = _env("SHOP", "arms")
	_grow = _env("GROW", "even")
	_most = int(_env("RUNS", "25"))
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)
	_save = root.get_node("SaveGame")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 5:
		return false
	if _frame == 5:
		_save.data["tutorial_seen"] = true
		_save.data["hero"] = _env("HERO", "knight")
		_begin_with(_env("START", "none"))
		return false
	if _app.run == null:
		if _runs >= _most:
			quit()
			return true
		_spend()
		_runs += 1
		_run_frames = 0
		_floor_taken = {}
		_floor_time = {}
		_boss_seen = {}
		_spent = {}
		_parts = {}
		_was_taken = 0.0
		_minded.clear()
		_skip.clear()
		_app.act("@run")
		# No path knows of ponds: it wades through them.
		_app.run._hero.collision_mask = 1
		if _env("GUARD", "0") == "1":
			_go_to_guard()
		return false
	var id: String = _app.current()
	if id == "":
		_run_frames += 1
		_watch()
		if _run_frames > 60 * 60 * 45:
			print("STUCK ", _app.run.stats())
			_app.run.finished.emit(false)
			return false
		_play()
	elif id in ["RunVictory", "RunDefeat"]:
		return _over(id == "RunVictory")
	else:
		_answer(id)
	return false


func _over(won: bool) -> bool:
	var run: Node = _app.run
	var stats: Dictionary = run.stats()
	var line := {"run": _runs, "won": won, "floor": run.floor_number, "stage": run.stage, "room": stats["room"], "by": stats["blame"], "min": snappedf(run._time / 60.0, 0.1),
		"kills": run.kills, "hp": int(run._hero.max_hp), "armor": int(run._hero.armor), "coins": int(run.coins), "weapon": stats["weapon"], "boons": run.boons.size(),
		"taken": _floor_taken, "time": _floor_time, "essence": run.essence, "altar": _save.data.get("altar", {}).duplicate(), "boss": _boss_seen, "spent": _spent}
	if run.finale:
		for part: String in _parts:
			line["cost_" + part] = [snappedf(_parts[part][0], 0.01), snappedf(_parts[part][1], 1)]
		line["guard"] = [run.finale.guard.phase, snappedf(run.finale.guard.hp / run.finale.guard.max_hp, 0.01), snappedf(run.finale._time, 1), run.finale.burning,
			"broken" if run.finale._broken else "", run.finale._world.get_script().resource_path.get_file() if run.finale._world else ""]
	_app.act("RunStats")
	for i in 12:
		var id: String = _app.current()
		if id in ["", "Main", "NewInPool", "RateGame", "AchievementToast"]:
			break
		if id == "RunChest":
			_pick_gift()
		_app.act({"RunStats": "RunRewards", "RunChest": "@take_reward", "NewRecord": "@home"}.get(id, "@next"))
	# It would have met the seraph in the hall.
	if _save.data.get("guard", {}).get("met", false):
		_save.data["guard"]["gift"] = true
	line["level"] = _save.level_for(_save.data["xp"])
	line["purse"] = int(_save.data["essence"])
	print("RUN ", JSON.stringify(line))
	if _app.current() != "":
		_app.act("@back")
	_app._end_run()
	_app._end_lobby()
	if won and _env("KEEP", "0") == "0":
		quit()
		return true
	return false


func _go_to_guard() -> void:
	_save.data["guard"] = _save.data.get("guard", {}).merged({"met": true, "gift": true})
	var run: Node = _app.run
	run._hero.max_hp = float(_env("HP", "62"))
	run._hero.hp = run._hero.max_hp
	run._hero.armor = float(_env("ARMOR", "12"))
	var arms := _env("ARMS", "").split("|", false)
	for id: String in arms:
		run._hero.give(id)
	run._hero.levels.assign([3, 3])
	run.boons.assign(["fury", "haste", "skin", "aegis"])
	run.damage_bonus = 1.25
	run.floor_number = 5
	run.stage = 3
	run._new_stage()


# --- between runs ---

func _begin_with(start: String) -> void:
	if start == "none":
		return
	var full := start == "full"
	var ranks := 5 if full else 2
	_save.data["altar"] = {"damage": ranks, "hp": ranks, "healing": ranks, "coins": ranks}
	_save.data["altar_on"] = {"damage": "damage", "hp": "hp", "energy": "healing", "coins": "coins"}
	_save.data["xp"] = 20000 if full else 3000
	var hero: String = _save.data["hero"]
	var learnt := []
	for branch: Array in Talents.tree(hero).values():
		for row: Dictionary in branch.slice(0, 4 if full else 2):
			learnt.append(row["id"])
	_save.data["talents"][hero] = learnt


## Everything that waits to be collected, then talents and the altar.
func _spend() -> void:
	if _grow == "none":
		# Every run is a first one, but for what START gave.
		_begin_with(_env("START", "none"))
		if _env("START", "none") == "none":
			_save.data["xp"] = 0
		return
	var Meta: GDScript = load("res://game/meta.gd")
	for id: String in Meta.achievements:
		if Meta.done(id) and not Meta.claimed(id):
			Meta.claim(id)
	for id: String in Meta.todays_quests():
		if Meta.quest_claimable(id):
			Meta.claim_quest(id)
	for id: String in Meta.mails:
		Meta.claim_mail(id)
	if Meta.login_ready():
		Meta.claim_login()
	var hero: String = _save.data["hero"]
	var branches := ["defense", "offense"] if _grow == "health" else ["offense", "defense"] if _grow == "damage" else (["defense", "offense"] if _runs % 2 else ["offense", "defense"])
	for i in 12:
		var bought := false
		for branch: String in branches:
			for row: Dictionary in Talents.tree(hero)[branch]:
				if Talents.learn(hero, row["id"]):
					bought = true
		if not bought:
			break
	var wishes: Array = {"health": ["hp", "healing", "damage", "coins"], "damage": ["damage", "energy", "hp", "luck"], "even": ["hp", "damage", "healing", "coins"]}[_grow]
	while true:
		# The cheapest of the wishes, the first of them when they cost the same.
		var best := ""
		for id: String in wishes:
			if Altar.price(id) > 0 and (best == "" or Altar.price(id) < Altar.price(best) * (0.7 if best == wishes[0] else 1.0)):
				best = id
		if best == "" or not Altar.buy(best):
			break
		Altar.choose(best)


func _pick_gift() -> void:
	var offers: Array = _app._result.get("chest", [])
	var best := 0
	for i in offers.size():
		if _worth(offers[i]) > _worth(offers[best]):
			best = i
	_app.picked["chest"] = best


# --- choices in a run ---

## How good a weapon looks to this player: rarity first, then whether it suits the way of fighting.
func _worth(id: String) -> float:
	var data: Node = root.get_node("Data")
	var row: Dictionary = data.weapon(id)
	var near: bool = row["kind"] == "melee" or float(row["reach"]) < 90
	var suits := 0.0 if _style == "mixed" else 0.6 if near == (_style == "close") else -0.6
	return RANKS.get(row["rarity"], 0) + suits + minf(float(row["damage"]) * int(row["pellets"]) * float(row["rate"]) / 60.0, 1.0)


func _answer(id: String) -> void:
	var run: Node = _app.run
	var hero: Node2D = run._hero
	match id:
		"Boon":
			var likes := {"vampire": 5, "fury": 5, "twin": 5, "aegis": 5, "haste": 4, "skin": 4, "laststand": 3, "siphon": 3, "ricochet": 2, "pierce": 3, "wind": 3, "thorns": 2}
			var picks: Array = _app.services.boons()
			var best: String = picks[0]
			for pick: String in picks:
				var like: float = likes.get(pick, 1) + _dice.randf()
				if like > likes.get(best, 1):
					best = pick
			_app.act("@do:boon:" + best)
		"FloorChest":
			var offers: Array = _app.services.offers()
			var best: String = offers[0]
			for weapon: String in offers:
				if _worth(weapon) > _worth(best):
					best = weapon
			_app.act("@do:take:" + best if _worth(best) > _worst(hero) else "@do:item")
		"SmithRoom":
			_app.act("@do:upgrade" if run.coins >= _app.services._smith_price() and (_shop != "arms" or run.stage == 2) else "@resume")
		"Oracle":
			_app.act("@do:bless:" + ("damage" if _grow == "damage" else "hp"))
		"Captive":
			_app.act("@do:free")
		"Mystic":
			_app.act("@do:mystic" if run.cells[run.at].get("spirit", "") != "orb" or _style == "far" else "@resume")
		"Secret":
			_app.act("@do:secret")
		_:
			_app.act("@resume")
	if _app.run and _app.current() == id and id != "Boon":
		_app.act("@resume")
	if _app.run and _app.current() not in ["", "Boon", "RunVictory", "RunDefeat"]:
		_app.act("@resume")


func _worst(hero: Node2D) -> float:
	var result := INF
	for id: String in hero.weapons:
		result = minf(result, _worth(id) if id != "" else -1.0)
	return result if hero.weapons.size() > 1 else -1.0


# --- playing ---

func _watch() -> void:
	var run: Node = _app.run
	var key := str(run.floor_number)
	_floor_taken[key] = _floor_taken.get(key, 0.0) + (run._hero.taken - _was_taken) / run._hero.max_hp
	if run.finale:
		var part := "p%d" % run.finale.guard.phase + ("s" if run.finale._squeeze >= 0 else "")
		if run.finale._world:
			part = String(run.finale._world.get_script().resource_path.get_file().get_basename())
		var row: Array = _parts.get(part, [0.0, 0.0])
		_parts[part] = [row[0] + (run._hero.taken - _was_taken) / run._hero.max_hp, row[1] + 1.0 / 60.0]
	_was_taken = run._hero.taken
	_floor_time[key] = _floor_time.get(key, 0.0) + 1.0 / 60.0
	if run._boss and run._boss.is_awake():
		var name := "%s-%d" % [key, run.stage]
		_boss_seen[name] = _boss_seen.get(name, 0.0) + 1.0 / 60.0
	var place := [run.floor_number, run.stage, run.at]
	if place != _last_room:
		_last_room = place
		_room_frames = 0
		_skip.clear()
		_minded.clear()
	_room_frames += 1
	var fight: bool = not run.enemies().is_empty()
	_spent["fight" if fight else "walk"] = _spent.get("fight" if fight else "walk", 0.0) + 1.0 / 60.0
	# A player finds the way out in the end; this one is put there.
	_idle = 0 if fight or run._room.locked else _idle + 1
	if _idle > 60 * 25:
		_idle = 0
		print("IDLE ", place, " ", run.cells[run.at]["type"], " ", run._hero.position, " portal ", run._portal.position if run._portal else null, " armed ", run._portal_armed, " reward ", run._reward != null, " focus ", run._focus.get("kind", ""), " route ", _route(), " doors ", run.cells[run.at]["doors"])
	if _idle == 0 and run._portal and _room_frames > 60 * 25 and not fight:
		run._hero.position = run._portal.position if run._portal_armed else run._portal.position + Vector2(0, 60)
	elif _idle == 0 and _room_frames > 60 * 25 and not fight and not run._room.locked:
		var way := _route()
		if way != Vector2i.ZERO:
			run._hero.position = Room.entrance(way) + Vector2(way) * 12


## True once the player has noticed this thing and had the time to act on it.
func _notices(thing: Object, late := 0.0) -> bool:
	var id := thing.get_instance_id()
	if not _minded.has(id):
		_minded[id] = _frame + 60.0 * (_skill[0] * _dice.randf_range(0.75, 1.4) + late) if _dice.randf() < _skill[1] else INF
	return _frame >= _minded[id]


func _play() -> void:
	var run: Node = _app.run
	var hero: Node2D = run._hero
	if not hero.is_alive() or run._done:
		run._controls.direction = Vector2.ZERO
		return
	if run.finale and run.finale._world:
		_elsewhere(run, run.finale._world)
		return
	if _frame < _next_choice:
		return
	_next_choice = _frame + int(60 * _skill[3] * _dice.randf_range(0.7, 1.3))
	var at := hero.position
	var foes: Array = run.enemies().filter(func(e: Node2D) -> bool: return is_instance_valid(e) and e.hp > 0)
	var nearest: Node2D = null
	for foe: Node2D in foes:
		if foe.is_awake() and (nearest == null or at.distance_to(foe.position) < at.distance_to(nearest.position)):
			nearest = foe
	run._controls.held = nearest != null
	if hero.energy < hero.weapon["energy"] * hero.energy_scale:
		hero.switch_weapon()
	if nearest and hero.ability_wait <= 0 and hero.energy >= hero.ability["cost"] + 6 and at.distance_to(nearest.position) < 110 and _dice.randf() < 0.25:
		run.use_ability()
	var goal := _goal(run, hero, nearest)
	if goal == Vector2.INF:
		return
	var fighting := nearest != null
	var straight: bool = run._room.walks(at, goal)
	var wanted: Vector2 = at.direction_to(goal) if straight else run._room.way(at, goal)
	if at.distance_to(goal) < 5:
		wanted = Vector2.ZERO
	if not fighting and not run._room.locked:
		_heading = wanted
		# Something in the way that no path knows of: a step aside.
		if _room_frames > 600 and _room_frames % 120 < 30:
			_heading = wanted.rotated(1.2 * _turn)
		run._controls.direction = _heading
		return
	# Sixteen ways to go and standing still, each by what it runs into.
	var best := INF
	var choice := Vector2.ZERO
	var here := 0.0
	for i in 17:
		var way := Vector2.ZERO if i == 16 else Vector2.from_angle(TAU * i / 16)
		var cost := _danger(run, hero, way)
		if i == 16:
			here = cost
		cost -= way.dot(wanted) * 1.1 + way.dot(_heading) * 0.15
		if cost < best:
			best = cost
			choice = way
	_heading = choice
	run._controls.direction = choice
	# Still in it whatever way one walks: a dash, if it comes to mind.
	if best > 5.0 and hero._cooldown <= 0 and _dice.randf() < _skill[2]:
		hero.dodge(choice if choice != Vector2.ZERO else Vector2.from_angle(_dice.randf() * TAU))


## In the places seen from the side.
func _elsewhere(run: Node, world: Node2D) -> void:
	if _frame < _next_choice:
		return
	_next_choice = _frame + int(60 * _skill[3] * _dice.randf_range(0.7, 1.3))
	var at: Vector2 = world.hero_at
	if world.has_method("over_hole"):
		run._controls.direction = Vector2.RIGHT
		if world.over_hole(world._x + 14.0):
			run.finale.jump()
		return
	if world.has_method("belt_y"):
		_falling(run, world)
		return
	# The ruins: to the nearest whole piece that nothing is about to strike.
	var bad := func(i: int) -> bool:
		if world.states[i][0] != "whole":
			return true
		return world._blows.any(func(blow: Array) -> bool: return blow[0] == "hand" and blow[4] == i and blow[1] > _skill[0] and blow[1] < 1.3)
	var on: int = world.under(at.x, at.y, 6.0)
	if not world._curtain.is_empty() and world._curtain[2] > -0.3 and world._curtain[3] == 0:
		if absf(world.curtain_x() - at.x) < 90 and _dice.randf() < _skill[1]:
			run._controls.direction = Vector2.ZERO if world._curtain[0] == "stop" else Vector2(1 if fmod(world.time, 0.4) < 0.2 else -1, 0)
			return
	var ending: bool = world._ending >= 0
	var goal := on
	if ending:
		run._controls.direction = Vector2(signf(240.0 - at.x), 0) if absf(240.0 - at.x) > 8 else Vector2.ZERO
		return
	if on < 0 or bad.call(on):
		goal = -1
		for i in world.PIECES.size():
			if not bad.call(i) and world.top_of(i) > at.y - 48 and (goal < 0 or absf(world._centre(i) - at.x) < absf(world._centre(goal) - at.x)):
				goal = i
	var way := 0.0
	if goal >= 0:
		var gap: float = world._centre(goal) - at.x
		way = signf(gap) if absf(gap) > 14 else 0.0
		if goal != on and on >= 0:
			run.finale.jump()
	for blow: Array in world._blows:
		if blow[1] < _skill[0]:
			continue
		if blow[0] == "ray" and blow[1] < 1.15 and absf(at.x - blow[2].x) < 20:
			way = signf(at.x - blow[2].x + 0.1)
		if blow[0] == "arm" and blow[1] > 0.55 and blow[1] < 1.2 and at.y > blow[2].y - 12 and at.y - 30 < blow[2].y + 12 and _dice.randf() < _skill[2]:
			run.finale.jump()
	run._controls.direction = Vector2(way, 0)


func _falling(run: Node, world: Node2D) -> void:
	if not world._belt.is_empty() and world._belt[1] > -0.2 and world._belt[2] == 0 and world.belt_y() < world._body().y + 90 and _dice.randf() < _skill[1]:
		run._controls.direction = Vector2.ZERO if world._belt[0] == "stop" else Vector2(1 if fmod(world.time, 0.5) < 0.25 else -1, 0)
		return
	var best := INF
	var choice := Vector2.ZERO
	for way: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
		var cost: float = absf(world.hero_at.x + way.x * 40 - 240.0) * 0.004
		for after: float in [0.15, 0.3, 0.45, 0.6, 0.8]:
			var spot: Vector2 = (world.hero_at + way * world.PACE * after).clamp(Vector2(20, 60), Vector2(460, 178)) + Vector2(0, -28)
			for thing: Array in world._things:
				if thing[2] < _skill[0]:
					continue
				var row: Array = world.PIECES[thing[0]]
				var off: Vector2 = (thing[1] - Vector2(0, row[1] * 1.15 * after) - spot).abs()
				if off.x < row[0].x + 12 and off.y < row[0].y + 16:
					cost += 5.0
			for blow: Array in world._blows:
				if blow[1] < _skill[0]:
					continue
				var wide := 17.0 if blow[0] == "feather" else 80.0
				if absf(blow[2] - spot.x) < wide and blow[1] + after > 0.7 and blow[1] < 1.5:
					cost += 3.0
		if cost < best:
			best = cost
			choice = way
	run._controls.direction = choice


## The drawn blows of the guard, his curtains and the bones of his small place.
func _guard_danger(final: Node, spot: Vector2, way: Vector2, after: float) -> float:
	var cost := 0.0
	for omen: Node2D in final._omens:
		if not _notices(omen):
			continue
		if omen.kind == "spiral":
			var was: float = omen._age
			omen._age += after
			cost += 6.0 if omen.contains(spot, omen.moment()) else 0.0
			omen._age = was
			continue
		var row: Dictionary = omen.look()
		var begins: float = omen.delay + row["warn"] / omen.tempo + (row["bite"][0] - row.get("warned", row["bite"][0])) / row["fps"]
		for frame in range(row["bite"][0], row["bite"][1] + 1):
			var due: float = begins + (frame - row["bite"][0]) / row["fps"] - omen._age
			if due < -0.12 or due > 1.1 or not omen.contains(spot, [row["sprite"], frame]):
				continue
			cost += 6.0 if after >= minf(due, 0.5) - 0.08 else 0.8
			break
	for curtain: Node2D in final._curtains:
		if not _notices(curtain):
			continue
		if curtain.has_method("hurts"):
			for ahead: float in [0.0, 0.12, 0.25, 0.4, 0.55, 0.75]:
				for near: float in [0.0, 0.06]:
					if curtain.hurts(spot, curtain._age + (after + ahead + near) * curtain.tempo):
						cost += 4.0 if ahead < 0.2 else 1.0
			# A burning hour is seen long before it strikes.
			if curtain.has_method("way_out") and _notices(curtain):
				cost += minf(curtain.way_out(spot), 80.0) * 0.05
			continue
		if curtain.kind == "wave":
			cost += 5.0 if curtain._age > 0.4 and absf(spot.x - curtain.lane()) > curtain.LANE - 8 else 0.0
		elif curtain._judged == 0 and curtain._age > curtain.TELL * 0.8:
			var gap: float = (spot.x - curtain.front()) * curtain.way
			if gap > -4 and gap < 60 + _skill[3] * 210:
				cost += 5.0 if (way != Vector2.ZERO) != (curtain.kind == "run") else 0.0
	if final._squeeze >= 0:
		cost += 5.0 if not final.HOLES[final._hole()].grow(-14).has_point(spot) else 0.0
	return cost


## What going this way for half a second costs.
func _danger(run: Node, hero: Node2D, way: Vector2) -> float:
	var cost := 0.0
	var pace: float = hero.speed
	for after: float in LOOK:
		var spot: Vector2 = hero.position + way * pace * after
		if way != Vector2.ZERO and (not run._room.inner().grow(-6).has_point(spot) or run._room.blocked(spot) or run._room.pit(spot)):
			cost += 4.0
			continue
		for shot: Node2D in run._enemy_shots:
			if hero.position.distance_to(shot.position) < 130 and _notices(shot):
				if (shot.position + shot.velocity * after).distance_to(spot + Vector2(0, -6)) < 13:
					cost += 6.0
		for tell: Node2D in run._tells:
			if tell.kind in ["suck", "blow", "prop", "cover", "dark", "ice"] or not _notices(tell):
				continue
			var left: float = tell.fill - tell._age
			match tell.kind:
				"puddle":
					cost += 2.5 if tell.contains(spot) else 0.0
				"chaser":
					cost += 5.0 if spot.distance_to(tell.position) < tell.radius else 0.0
				"shrink":
					cost += 6.0 if spot.distance_to(tell.position) > tell.radius - 14 else 0.0
				"curse":
					cost += (4.0 if (way != Vector2.ZERO) != tell.still else 0.0) if left < 0.4 else 0.0
				"disc":
					cost += 5.0 if spot.distance_to(tell.disc_at()) < 24 else 0.0
				"wave":
					cost += 5.0 if absf(spot.distance_to(tell.position) - (tell._age + after) * tell.speed) < 12 and not tell.sheltered(spot) else 0.0
				_:
					if left < 1.1 and tell.contains(spot):
						# Worse the nearer the blow; a place left in time costs little.
						cost += 6.0 if after >= minf(left, 0.5) - 0.05 else 1.0
		if run.finale:
			cost += _guard_danger(run.finale, spot, way, after)
		for foe: Node2D in run.enemies():
			if not foe.is_awake():
				continue
			var gap: float = spot.distance_to(foe.position + foe.velocity * after)
			if gap < foe.radius + 11:
				cost += 4.0
			elif gap < foe.radius + 22:
				cost += 1.0
			var rush: Vector2 = foe._aimed if foe._aimed != Vector2.ZERO else foe._charge.normalized() if foe._charge_left > 0 else Vector2.ZERO
			if rush != Vector2.ZERO and not foe.is_boss and _notices(foe):
				var off: Vector2 = spot - foe.position
				if off.dot(rush) > 0 and off.dot(rush) < 95 and absf(off.dot(rush.orthogonal())) < 14:
					cost += 4.0
	for trap: Node2D in run.traps:
		if not trap.off and hero.position.distance_to(trap.position) < 70 and _notices(trap):
			cost += 3.0 if (hero.position + way * pace * 0.3).distance_to(trap.position) < 20 else 0.0
	return cost


## Where to be: beside a foe at the distance of the style, or at the next thing to do.
func _goal(run: Node, hero: Node2D, nearest: Node2D) -> Vector2:
	var at := hero.position
	if nearest:
		var reach: float = hero.weapon["reach"]
		var away: float = {"close": minf(reach * 0.55, 60.0), "far": reach * 0.85, "mixed": reach * 0.65}[_style]
		if _dice.randf() < 0.03:
			_turn = -_turn
		return run._room.free_near((nearest.position + nearest.position.direction_to(at).rotated(0.45 * _turn) * clampf(away, 20.0, 130.0)).clamp(Vector2(30, 34), Room.SIZE - Vector2(30, 30)))
	if run._portal:
		if not run._portal_armed and at.distance_to(run._portal.position) < 30:
			return run._portal.position + Vector2(0, 60)
		return run._portal.position
	if run._room.locked:
		return Room.SIZE / 2
	var info: Dictionary = run.cells[run.at]
	if run._reward:
		return run._reward.position
	if _room_frames < 1500:
		for arm: Array in run.loot.arms_left():
			if not _skip.has(arm[0]) and _worth(arm[0]) > _worst(hero):
				if run._focus.get("kind", "") == "arm" and at.distance_to(arm[1]) < 26:
					_skip[arm[0]] = true
					run.use()
				return arm[1]
		if run._stall:
			var slot := _want(run, hero)
			if slot >= 0:
				if run._focus.get("kind", "") == "ware" and run._focus.get("slot", -1) == slot:
					_skip["ware%d" % slot] = true
					run.use()
				return run._stall.PLACE + Vector2(run._stall._slots[slot], 14)
		elif run._feature and not info["used"] and not _skip.has("feature") and info["type"] != "altar":
			if run._focus.get("kind", "") == "feature":
				_skip["feature"] = true
				run.use()
				return Vector2.INF
			return run._feature.position
	var direction: Vector2i = _route()
	var side: float = (at - Room.SIZE / 2).dot(Vector2(direction.y, direction.x))
	var door: Vector2 = Room.entrance(direction)
	return door + Vector2(direction) * 24 if absf(side) < 10 and run._room.sees(at, door) else door


## The ware worth its price now, -1 for none.
func _want(run: Node, hero: Node2D) -> int:
	var list: Array = _app.services.wares()
	var hurt: float = 1.0 - hero.hp / hero.max_hp
	var order: Array = []
	if run._stall.kind == "merchant":
		if hurt > (0.35 if _shop == "health" else 0.6):
			order.append(4)
		if _shop != "smith":
			var arms := [0, 1, 2].filter(func(i: int) -> bool: return _worth(list[i]["id"]) > _worst(hero) + 0.3)
			arms.sort_custom(func(a: int, b: int) -> bool: return _worth(list[a]["id"]) > _worth(list[b]["id"]))
			order.append_array(arms)
		order.append(3)
	else:
		if hurt > 0.4:
			order.append(0)
		if _shop == "health":
			order.append(2)
	for slot: int in order:
		if not list[slot]["sold"] and not _skip.has("ware%d" % slot) and run.coins >= list[slot]["price"]:
			return slot
	return -1


## Every room of the stage before its boss, as one who wants the loot goes.
func _route() -> Vector2i:
	var cells: Dictionary = _app.run.cells
	var start: Vector2i = _app.run.at
	var first := {start: Vector2i.ZERO}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var info: Dictionary = cells[cell]
		if cell != start and not info["visited"] and not info["type"] in ["mini", "boss"]:
			return first[cell]
		for direction: Vector2i in info["doors"]:
			if not first.has(cell + direction):
				first[cell + direction] = direction if cell == start else first[cell]
				queue.append(cell + direction)
	for cell: Vector2i in first:
		if cells[cell]["type"] in ["mini", "boss"] and cell != start:
			return first[cell]
	return Vector2i.ZERO
