extends RefCounted
## Everything that lies on the floor or can be smashed, and what items do.

const Reactions := preload("res://game/reactions.gd")
const Altar := preload("res://game/altar.gd")
const Meta := preload("res://game/meta.gd")
const Unlocks := preload("res://game/unlocks.gd")
const Beacon := preload("res://game/beacon.gd")
const RARITY := {"common": Color("d8d0f5"), "rare": Color("27d3f5"), "epic": Color("ff4fc0"), "legend": Color("ffe45e")}
const DROP_CHANCE := 0.06
## Coins picked up count for this much of their face value.
const COIN_SHARE := 0.1
## Coins a foe leaves for every point of what it cost to place.
const COIN_OF_FOE := 0.14
const ENERGY_CHANCE := 0.2
const BOOST_TIME := 10.0
## Fresh loot lies for a moment, so that it is seen before it is taken.
const SETTLE := 0.45
const RARITY_COLUMNS: Array[String] = ["common", "rare", "epic", "legend"]

var run: Node
## Things flying or waiting to be picked up: [node, item id, coins override]
var pickups: Array = []
## Breakable furniture: [node, key inside the room]
var breakables: Array = []
## Experience crumbs flying to the hero: picture only, the XP is already counted.
var _motes: Array = []
var _pull := false
## Weapons lying on the floor: [node, weapon id].
var arms: Array = []


func clear() -> void:
	pickups.clear()
	breakables.clear()
	_motes.clear()
	arms.clear()
	_pull = false


## A rarity rolled with the weights of a floor (data/floors.csv).
func roll_rarity(floor_number: int) -> String:
	var row: Dictionary = Data.floors[str(clampi(floor_number, 1, Data.floors.size()))]
	var total := 0.0
	for rarity in RARITY_COLUMNS:
		total += row[rarity]
	var roll: float = run.random.randf() * total
	for rarity in RARITY_COLUMNS:
		roll -= row[rarity]
		if roll <= 0:
			# The altar's fortune lifts some of the common finds.
			if rarity == "common" and Altar.rank("luck") > 0 and run.random.randf() < Altar.total("luck"):
				return "rare"
			return rarity
	return "common"


## A random id of the given kinds, optionally of one rarity.
func pick(kinds: Array, rarity := "") -> String:
	var pool: Array = Data.items.keys().filter(func(id: String) -> bool:
		return Data.items[id]["kind"] in kinds and (rarity == "" or Data.items[id]["rarity"] == rarity))
	return "" if pool.is_empty() else pool[run.random.randi() % pool.size()]


## A weapon suited to a floor, not below the given rarity and not one already held.
func roll_weapon(floor_number: int, held: Array, at_least := "common") -> String:
	var rarity := roll_rarity(floor_number)
	if RARITY_COLUMNS.find(rarity) < RARITY_COLUMNS.find(at_least):
		rarity = at_least
	var pool: Array = []
	# A rarity with nothing open yet gives way to the one below.
	for at in range(RARITY_COLUMNS.find(rarity), -1, -1):
		pool = Unlocks.weapons(RARITY_COLUMNS[at]).filter(func(id: String) -> bool: return not id in held)
		if not pool.is_empty():
			break
	return pool[run.random.randi() % pool.size()]


func drop_weapon(id: String, where: Vector2) -> void:
	var inner: Rect2 = run._room.inner().grow(-12)
	var spot: Vector2 = run._room.free_near(where.clamp(inner.position, inner.end))
	place_weapon(id, spot)
	if Data.weapon(id)["rarity"] == "legend":
		run.herald(spot)


func place_weapon(id: String, where: Vector2) -> void:
	var node := Sprite2D.new()
	node.texture = SpriteLibrary.icon(id)
	node.position = where
	# The element shows over the weapon before the hero is near enough for the card.
	var element := String(Data.weapon(id)["element"])
	if element != "":
		# The same sign as the mark it leaves on enemies.
		var mark := Sprite2D.new()
		mark.texture = SpriteLibrary.frame("fx-mark-" + element)
		mark.position = Vector2(0, -14)
		node.add_child(mark)
	run._world.add_child(node)
	Beacon.dress(node, RARITY[Data.weapons[id]["rarity"]])
	arms.append([node, id])


func arms_left() -> Array:
	return arms.map(func(entry: Array) -> Array: return [entry[1], entry[0].position])


## The weapons on the floor crumble away.
func discard_arms() -> void:
	for entry: Array in arms:
		run.effect("fx-teleport", entry[0].position)
		entry[0].queue_free()
	arms.clear()


## The weapon the hero stands next to, empty when there is none.
func near_arm() -> Array:
	var best := 26.0
	var found: Array = []
	for entry: Array in arms:
		var distance: float = entry[0].position.distance_to(run.hero().position)
		if distance < best:
			best = distance
			found = entry
	return found


## Picks the weapon up; the one it replaces stays on the floor.
func take_arm(entry: Array) -> void:
	var hero: Node2D = run.hero()
	arms.erase(entry)
	entry[0].queue_free()
	Meta.discover("weapons", entry[1])
	Sound.play("pickup")
	run.effect("fx-pickup", hero.position)
	var dropped: String = hero.give(entry[1])
	if dropped != "":
		place_weapon(dropped, hero.position + Vector2(0, 6))
	run.toast(Data.weapons[entry[1]]["name"])


## A passive item (equipment or relic) suited to a floor.
func roll_passive(floor_number: int) -> String:
	var id := pick(["equip", "relic"], roll_rarity(floor_number))
	return id if id != "" else pick(["equip", "relic"])


func drop(id: String, where: Vector2, coins := -1.0) -> void:
	if id == "":
		return
	var inner: Rect2 = run._room.inner().grow(-8)
	var spot: Vector2 = where + Vector2(run.random.randf_range(-10, 10), run.random.randf_range(-8, 8))
	var node: AnimatedSprite2D = run._sprite(id, run._room.free_near(spot.clamp(inner.position, inner.end)))
	node.set_meta(&"wait", SETTLE)
	pickups.append([node, id, coins])


func mote(sprite: String, where: Vector2) -> void:
	var node: AnimatedSprite2D = run._sprite(sprite, where)
	node.set_meta(&"wait", SETTLE)
	_motes.append(node)


## In a fight only energy falls; the rest waits for the chest that closes it.
func drop_from_enemy(enemy: Node2D) -> void:
	run.spoils["coins"] += enemy.cost * COIN_OF_FOE
	if enemy.is_boss:
		return
	if run.random.randf() < ENERGY_CHANCE * (2.0 if run.boons.has("scavenger") else 1.0):
		drop("it-orb-blue", enemy.position)
	if run.random.randf() < DROP_CHANCE:
		var roll: float = run.random.randf()
		var kinds: Array = ["food", "potion"] if roll < 0.55 else ["orb"] if roll < 0.8 else ["loot"] if roll < 0.97 else ["scroll"]
		run.spoils["items"].append(pick(kinds))


## Deeper floors hold more foes, not more gold: any floor pays for about half a weapon.
func thrift() -> float:
	return float(Data.floors["1"]["budget"]) / float(Data.floors[str(clampi(run.floor_number, 1, Data.floors.size()))]["budget"])


func hero_weapons() -> Array:
	return run.hero().weapons


## Pulls everything left in the room to the hero.
func pull_all() -> void:
	_pull = true


## Takes what is left at once; used when the hero walks out of a room.
func collect_all() -> void:
	for entry: Array in pickups.duplicate():
		if not _waits(entry[1]):
			_collect(entry)


## Healing stays on the floor while the hero is unhurt, energy orbs while full.
func _waits(id: String) -> bool:
	var effect: String = Data.items[id]["effect"]
	if effect == "energy" and Data.items[id]["kind"] == "orb":
		return run.hero().energy >= run.hero().max_energy
	return effect == "heal" and run.hero().hp >= run.hero().max_hp


func step(delta: float) -> void:
	var hero: Node2D = run.hero()
	for entry: Array in pickups.duplicate():
		var node: Node2D = entry[0]
		var distance := node.position.distance_to(hero.position)
		var wait: float = node.get_meta(&"wait") - delta
		node.set_meta(&"wait", wait)
		if _waits(entry[1]) or wait > 0:
			continue
		if distance < 11:
			_collect(entry)
		elif _pull or distance < 28 + hero.magnet:
			node.position = node.position.move_toward(hero.position, (260 if _pull else 160) * delta)
	for node: Node2D in _motes.duplicate():
		var wait: float = node.get_meta(&"wait") - delta
		node.set_meta(&"wait", wait)
		if wait <= 0:
			node.position = node.position.move_toward(hero.position, 240 * delta)
			if node.position.distance_to(hero.position) < 8:
				_motes.erase(node)
				node.queue_free()
	for entry: Array in breakables.duplicate():
		var node: Node2D = entry[0]
		var centre := node.position + Vector2(0, -4)
		var broken := centre.distance_to(hero.position) < 13
		for shot: Node2D in run._shots:
			broken = broken or shot.position.distance_to(centre) < 10
		if broken:
			_smash(entry)


## A melee swing breaks the furniture it passes through.
func swing(from: Vector2, aim: Vector2, reach: float, half: float) -> void:
	for entry: Array in breakables.duplicate():
		var offset: Vector2 = entry[0].position - from
		if offset.length() <= reach + 6 and absf(aim.angle_to(offset)) <= half:
			_smash(entry)


func _smash(entry: Array) -> void:
	var node: Node2D = entry[0]
	breakables.erase(entry)
	run.cells[run.at].get_or_add("broken", {})[entry[1]] = true
	run.effect("fx-poof", node.position)
	run.effect("fx-dust", node.position)
	Sound.play("kill")
	run._lay("dec-deb-wood", node.position)
	run._lay(["dec-deb-plank", "dec-deb-vase", "dec-deb-glass", "dec-deb-metal"][run.random.randi() % 4], node.position + Vector2(6, 3))
	var roll: float = run.random.randf()
	if run.fighting():
		if roll < 0.2:
			drop("it-orb-blue", node.position)
	elif roll < 0.5:
		drop("it-coin-copper", node.position, 1 + run.floor_number)
	elif roll < 0.6:
		drop(pick(["food"]), node.position)
	elif roll < 0.9:
		drop(pick(["loot"]), node.position)
	node.queue_free()


func _collect(entry: Array) -> void:
	pickups.erase(entry)
	var item_kind: String = Data.items[entry[1]]["kind"]
	Meta.discover("items", entry[1])
	if item_kind == "coin":
		Meta.count("coins_earned", int(maxf(entry[2], Data.items[entry[1]]["value"])))
	elif item_kind == "potion":
		Meta.count("potions")
	if item_kind == "scroll" or item_kind == "key":
		run.effect("fx-levelup", run.hero().position)
	Sound.play({"coin": "coin", "potion": "potion", "scroll": "scroll", "key": "key"}.get(item_kind, "pickup"))
	run.effect("fx-hit", entry[0].position)
	var before: float = run.coins
	apply(entry[1], entry[2])
	if item_kind == "coin":
		run.gain(entry[0].position, run.coins - before)
	entry[0].queue_free()


## Gives the hero an item: a passive stays for the run, the rest acts at once.
func apply(id: String, coins := -1.0) -> void:
	var item: Dictionary = Data.items[id]
	var hero: Node2D = run.hero()
	var value: float = item["value"]
	var enemies: Array = run.enemies().filter(func(enemy: Node2D) -> bool: return enemy.is_awake() and enemy.hp > 0)
	if item["kind"] in ["equip", "relic"]:
		hero.wear(id)
		run.toast("%s: %s" % [item["name"], describe(id)])
		return
	match item["effect"]:
		"coins":
			run.coins += (value if coins < 0 else coins) * COIN_SHARE * thrift() * (1.0 + hero.greed)
		"heal":
			hero.heal(hero.max_hp * value, "found")
			run.feedback("fb-heal")
			Sound.play("heal")
			run.effect("fx-heal", hero.position + Vector2(0, -10))
		"energy":
			hero.energy = minf(hero.energy + value, hero.max_energy)
		"xp":
			run.xp += int(value)
		"key":
			run.keys += int(value)
		"speed_boost":
			hero.boost(value, 0.0, BOOST_TIME)
		"power_boost":
			hero.boost(0.0, value, BOOST_TIME)
		"shield":
			hero.shield(value)
			Sound.play("invisible")
			run.effect("fx-shield", hero.position + Vector2(0, -8))
		"bomb":
			Sound.play("explosion")
			var blasts := ["hero-blackhole", "hero-deathray", "hero-firewave", "hero-thunder", "hero-chain", "hero-nova"]
			run.effect(blasts[run.random.randi() % blasts.size()], hero.position)
			run.screen_fx.flash("fx-flash-white")
			for enemy: Node2D in enemies:
				run.combat.strike(enemy, value * hero.strength(), Vector2.ZERO, "", 0.0, "", false, false)
		"freeze":
			Sound.play("timestop")
			run.effect("fx-gravwave", hero.position)
			for enemy: Node2D in enemies:
				enemy.afflict("freeze")
		"map":
			for cell: Vector2i in run.cells:
				run.cells[cell]["visited"] = true
			for cell: Vector2i in run.cells:
				run.cells[cell]["revealed"] = true
			run._map.show_map(run.cells, run.at)
			run.effect("fx-scan", hero.position)
	if item["kind"] not in ["coin", "gem", "loot", "orb"] or item["effect"] in ["bomb", "map"]:
		run.toast(item["name"])


static func describe(id: String) -> String:
	var item: Dictionary = Data.items[id]
	var value: float = item["value"]
	var percent := "+%d%%" % roundi(value * 100)
	match item["effect"]:
		"armor": return "+%d armor" % value
		"hp": return "+%d max HP" % value
		"speed": return percent + " speed"
		"greed": return percent + " coins"
		"damage": return percent + " damage"
		"rate": return percent + " attack speed"
		"crit": return percent + " crit"
		"lifesteal": return percent + " lifesteal"
		"cooldown": return "-%d%% cooldown" % roundi(value * 100)
		"energy": return "+%d max energy" % value
		"energy_regen": return "+%d energy per second" % value
		"regen": return "+%.1f HP per second" % value
		"magnet": return "wider pickup reach"
		"block": return "blocks a hit every %d s" % value
	return ""
