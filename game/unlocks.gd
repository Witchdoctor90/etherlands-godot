extends RefCounted
## What can be found grows as the player plays. Weapons are never bought: each pack of
## five joins the loot after something done, and so do the three strongest powers.
## Nothing is stored but what was already announced: the counters say the rest.

const Meta := preload("res://game/meta.gd")
const Data_ := preload("res://autoload/data.gd")

## Open from the start beside every common and the heroes' own weapons.
const STARTERS := {"rare": 26, "epic": 10, "legend": 2}
const PACK := {"rare": 2, "epic": 2, "legend": 1}
const LOCKED_BOONS: Array[String] = ["twin", "fire", "vampire"]
## In the order they are expected to be met: [counter, goal, power or "" for a weapon pack].
const STEPS := [
	["bosses", 1, ""], ["kills", 150, ""], ["bosses", 3, "fire"], ["kills", 500, ""], ["bosses", 6, ""],
	["kills", 1200, ""], ["wins", 1, "twin"], ["bosses", 10, ""], ["kills", 2500, ""], ["bosses", 16, ""],
	["wins", 3, "vampire"], ["kills", 4500, ""], ["bosses", 24, ""], ["wins", 6, ""], ["bosses", 34, ""],
	["kills", 7500, ""], ["bosses", 46, ""], ["wins", 10, ""], ["bosses", 60, ""], ["kills", 12000, ""],
	["bosses", 80, ""], ["wins", 15, ""], ["bosses", 105, ""], ["kills", 20000, ""], ["wins", 25, ""],
	["bosses", 135, ""]]
const GOALS := {"bosses": "Defeat %d bosses", "kills": "Defeat %d enemies", "wins": "Win %d runs"}

## weapon id -> index of the step that opens it; absent means open.
static var _locks: Dictionary = {}


static func locks() -> Dictionary:
	if not _locks.is_empty():
		return _locks
	var weapons: Dictionary = Data_.load_table("weapons")
	var own: Array = Data_.load_table("heroes").values().map(func(row: Dictionary) -> String: return row["weapon"])
	var held := {}
	for rarity: String in STARTERS:
		var pool: Array = weapons.keys().filter(func(id: String) -> bool:
			return weapons[id]["rarity"] == rarity and not id in own)
		# Starters are taken evenly across the table, so that every kind of weapon is there.
		var starters := {}
		for i in int(STARTERS[rarity]):
			starters[pool[i * pool.size() / int(STARTERS[rarity])]] = true
		held[rarity] = pool.filter(func(id: String) -> bool: return not starters.has(id))
	var steps := range(STEPS.size()).filter(func(i: int) -> bool: return STEPS[i][2] == "")
	for rarity: String in PACK:
		var at := 0
		for id: String in held[rarity]:
			# Dealt round the packs, a rarity at a time.
			_locks[id] = steps[(at / int(PACK[rarity])) % steps.size()]
			at += 1
	return _locks


static func reached(step: int) -> bool:
	return Meta.value_of(STEPS[step][0]) >= int(STEPS[step][1])


static func weapon_open(id: String) -> bool:
	return not locks().has(id) or reached(locks()[id])


static func boon_open(id: String) -> bool:
	for i in STEPS.size():
		if STEPS[i][2] == id:
			return reached(i)
	return true


## Weapons that can turn up, of one rarity or of all.
static func weapons(rarity := "") -> Array:
	return Data.weapons.keys().filter(func(id: String) -> bool:
		return (rarity == "" or Data.weapons[id]["rarity"] == rarity) and weapon_open(id))


## The weapons a step brings.
static func pack(step: int) -> Array:
	return locks().keys().filter(func(id: String) -> bool: return locks()[id] == step)


## Steps met and not yet told; they are marked as told.
static func fresh() -> Array:
	var told := Meta.section("unlocked")
	var found := []
	for i in STEPS.size():
		if reached(i) and not told.has(str(i)):
			told[str(i)] = true
			found.append(i)
	return found


## The next thing to open, empty when all is open: what to do and how far it is.
static func next() -> String:
	for i in STEPS.size():
		if not reached(i):
			var goal := int(STEPS[i][1])
			var what: String = GOALS[STEPS[i][0]] % goal if goal > 1 else {"bosses": "Defeat a boss", "wins": "Win a run"}[STEPS[i][0]]
			return "%s (%d/%d)" % [what, Meta.value_of(STEPS[i][0]), goal]
	return ""
