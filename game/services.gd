extends RefCounted
## Screens and effects of the special rooms. Prices follow the balance table.

const Captives := preload("res://game/captives.gd")
const Unlocks := preload("res://game/unlocks.gd")
const Boons := preload("res://game/boons.gd")
const Meta := preload("res://game/meta.gd")
const Loot := preload("res://game/loot.gd")
const Forge := preload("res://game/forge.gd")
const Difficulty := preload("res://game/difficulty.gd")
const HEAL_PRICE := 45
const POTION_PRICE := 40
const POTION_HEALS := 18
const ELIXIR_PRICE := 55
## Lasts for the run, so it costs more than what is drunk and gone.
const TONIC_PRICE := 90
const TONIC_GIVES := 8
const SMITH_PRICE := 75
const SPIRIT_OFFERS := {"orb": ["STRANGE ORB", "Give me a third of your max HP, and strike twice as hard."],
	"phoenix": ["THE PHOENIX", "When you fall: rise at full health, burn all foes, +50% damage."],
	"cat": ["THE LUCKY CAT", "100 coins now, and half price everywhere in this run."],
	"tree": ["THE OLD TREE", "+50% max HP, a full heal, and 12% healed after every fight."],
	"seraph": ["THE SERAPH", "A blessed shield blocks a hit every 5 s."]}
## The only spirit that takes something, and so the only one that can be refused.
const ASKING := ["orb"]
const WEAPON_PRICE := {"common": 240, "rare": 300, "epic": 380, "legend": 500}
const ITEM_PRICE := {"common": 120, "rare": 160, "epic": 220, "legend": 300}

var run: Node
var _item := ""
## The next tap on a power strikes it from the run instead of taking it.
var banishing := false

const BOON_CHANCE := {2: 60, 3: 30, 4: 10}
const REROLL_PRICE := 40
const REROLL_STEP := 20
const BANISH_PRICE := 60
## What a new roll costs in gems: of powers when coins are short, of a merchant's goods.
const REROLL_GEMS := 5


## Three weapons and one passive item per special room, the same while the hero stays there.
func offers() -> Array:
	var cell: Dictionary = run.cells[run.at]
	# Kept in the room, so that a restart of the app does not roll new goods.
	if not cell.has("offers"):
		var tier: int = run.floor_number
		# A key opens the richer lock of a chest.
		if cell["type"] == "chest" and run.keys > 0:
			run.keys -= 1
			tier += 1
		var list := []
		while list.size() < 3:
			var rarity: String = run.loot.roll_rarity(tier)
			# The best arms are found and never sold.
			if rarity == "legend" and cell["type"] == "merchant":
				rarity = "epic"
			var pool: Array = Unlocks.weapons().filter(func(id: String) -> bool:
				return Data.weapons[id]["rarity"] == rarity and not id in run._hero.weapons and not list.has(id))
			list.append(pool[run.random.randi() % pool.size()])
		cell["offers"] = list
		cell["item"] = run.loot.roll_passive(tier)
		run.checkpoint()
	_item = cell["item"]
	return cell["offers"]


## Three powers the run does not have; the same three until one is taken or rolled anew.
## Only the boss that closes a floor makes such an offer.
func boons() -> Array:
	# The arena stays on one floor: there a choice belongs to its wave.
	var key: int = run.arena_done * 1000 if run.mode == "arena" else run.floor_shown() * 10
	if run.boon_offer.get("key", -1) != key:
		var picks: Array = []
		while picks.size() < 3:
			var next := _roll_boon(picks)
			if next == "":
				break
			picks.append(next)
		run.boon_offer = {"key": key, "picks": picks}
		banishing = false
		run.checkpoint()
	return run.boon_offer["picks"]


## A rarity first, then a power of it; "" when the pool is empty.
func _roll_boon(skip: Array) -> String:
	var pools := {}
	for id: String in Boons.ALL:
		if not (id in run.boons or id in run.banished or id in skip) and Unlocks.boon_open(id):
			pools.get_or_add(Boons.ALL[id][3], []).append(id)
	if pools.is_empty():
		return ""
	var total := 0
	for rarity: int in pools:
		total += BOON_CHANCE[rarity]
	var roll := randi() % total
	for rarity: int in pools:
		roll -= BOON_CHANCE[rarity]
		if roll < 0:
			return pools[rarity].pick_random()
	return ""


func reroll_price() -> int:
	return cost(REROLL_PRICE + REROLL_STEP * run.rerolls)


func banish_price() -> int:
	return cost(BANISH_PRICE)


func item_offer() -> String:
	offers()
	return _item


## Returns the live version of a room screen, or nothing for the other screens.
func screen(id: String) -> Dictionary:
	var coins := int(run.coins)
	match id:
		"Boon":
			var picks := []
			for boon: String in boons():
				picks.append([Boons.ALL[boon][0], "@do:boon:" + boon])
			return _data("THE BOSS HAS FALLEN", ["Choose one power for the rest of the run."], picks, "por-myst-oracle")
		"SmithRoom":
			return _data("BLACKSMITH", ["%s +%d to +%d: +15%% damage" % [_name(run._hero.weapon["id"]), run.weapon_level, run.weapon_level + 1], "Coins: %d" % coins],
				[["Upgrade  %d" % _smith_price(), "@do:upgrade"], ["Leave", "@resume"]], "por-folk-smith")
		"Oracle":
			return _data("THE ORACLE SPEAKS", ["Choose one blessing for this run."],
				[["+42 max HP", "@do:bless:hp"], ["+50% damage", "@do:bless:damage"], ["Legendary weapon", "@do:bless:weapon"]], "por-myst-oracle")
		"Captive":
			var held: Dictionary = Captives.ALL[prisoner()]
			return _data(held["title"], [held["plea"]], [["Set free", "@do:free"], ["Leave", "@resume"]], held["portrait"])
		"Mystic":
			var spirit: String = run.cells[run.at].get("spirit", "orb")
			var offer: Array = SPIRIT_OFFERS[spirit]
			return _data(offer[0], [offer[1]], [["Accept", "@do:mystic"]] + ([["Leave", "@resume"]] if spirit in ASKING else []), "por-myst-" + spirit)
		"Bets":
			var bets := []
			for bet: String in run.pact.offers():
				bets.append([run.pact.words(bet), "@do:pact:" + bet])
			return _data("PLACE YOUR BET", ["Lose, and the bookie takes as much essence as you stood to win."], bets + [["Not now", "@resume"]], "por-bookie")
		"CurseOffer":
			return _data("CURSE", ["A gift with a price."], [["Accept", "@do:curse"], ["Decline", "@resume"]], "ic-curse-01")
		"Secret":
			return _data("SECRET STASH", ["A pile of forgotten coins."], [["Take 40 coins", "@do:secret"]], "it-coin-gold")
		"FloorChest":
			var buttons := []
			for weapon: String in offers():
				buttons.append(["%s (%s)" % [_name(weapon), Data.weapons[weapon]["rarity"]], "@do:take:" + weapon])
			var item := item_offer()
			buttons.append(["%s (%s)" % [Data.items[item]["name"], run.loot.describe(item)], "@do:item"])
			buttons.append(["Leave", "@resume"])
			return _data("CHOOSE A REWARD", ["Take one, the others are lost."], buttons, "chest-open")
	return {}


## Performs "@do:..." and returns the screen to show next, or "" to go back to the run.
func act(command: String, argument: String) -> String:
	var next := _act(command, argument)
	if next != "MerchantBroke":
		if command == "upgrade":
			Meta.count("upgrades")
		elif command == "brew":
			Meta.count("potions")
		elif command in ["bless", "mystic"]:
			Meta.count("blessings")
		elif command == "free":
			Meta.count("captives")
	if next == "MerchantBroke":
		Sound.play("error")
	elif command in ["buy", "upgrade"]:
		Sound.play("buy")
	elif command == "brew":
		Sound.play("potion")
	elif command in ["mystic", "bless", "free", "boon"]:
		Sound.play("curse" if command == "mystic" else "holy")
	return next


func _act(command: String, argument: String) -> String:
	var hero: Node = run._hero
	match command:
		"buy":
			# A slot of the merchant's counter: three weapons, an item, healing.
			var slot := int(argument)
			var cell: Dictionary = run.cells[run.at]
			if slot == 4:
				if _healed():
					return ""
				if not _pay(wares()[slot]["price"]):
					return "MerchantBroke"
				hero.heal(hero.max_hp * 0.5)
				cell["healed"] = true
			elif slot == 3:
				if cell.get("item_sold", false):
					return ""
				if not _pay(wares()[slot]["price"]):
					return "MerchantBroke"
				run.loot.apply(item_offer())
				cell["item_sold"] = true
			else:
				var weapon: String = offers()[slot]
				if slot in cell.get("arms_sold", []):
					return ""
				if not _pay(wares()[slot]["price"]):
					return "MerchantBroke"
				cell["arms_sold"] = cell.get("arms_sold", []) + [slot]
				Meta.discover("weapons", weapon)
				# The old one goes down behind the hero, out of the way of the counter.
				_equip(weapon, Vector2(0, 40))
		"item":
			Meta.count("chests")
			run.loot.apply(item_offer())
			run.use_feature()
		"upgrade":
			if not _pay(_smith_price()):
				return "MerchantBroke"
			run.weapon_level += 1
			run.use_feature()
			return "SmithDone"
		"fuse":
			var rarity := Forge.fused_rarity(hero.weapons[0], hero.weapons[1])
			if rarity == "":
				return ""
			if not _pay(cost(Forge.FUSE_PRICE[rarity])):
				return "MerchantBroke"
			var made := Forge.fuse(hero.weapon["id"], hero.weapons[1 - hero.slot], run.random)
			hero.fuse(made)
			Meta.discover("weapons", made)
			run.use_feature()
			run.toast("Fused: " + _name(made))
		"brew":
			# A slot of the alchemist's counter; each is sold once.
			var cell: Dictionary = run.cells[run.at]
			var slot := int(argument)
			if slot in cell.get("brews_sold", []):
				return ""
			if not _pay(wares()[slot]["price"]):
				return "MerchantBroke"
			match slot:
				0:
					hero.heal(POTION_HEALS)
				1:
					hero.energy = hero.max_energy
				2:
					hero.max_hp += TONIC_GIVES
					hero.heal(TONIC_GIVES)
			cell["brews_sold"] = cell.get("brews_sold", []) + [slot]
		"bless":
			if argument == "hp":
				hero.max_hp += 42
				hero.heal(42)
			elif argument == "damage":
				run.damage_bonus *= 1.5
			else:
				var legends: Array = Data.weapons.keys().filter(func(id: String) -> bool:
					return Data.weapons[id]["rarity"] == "legend" and not id in hero.weapons)
				run.loot.drop_weapon(legends[run.random.randi() % legends.size()], hero.position + Vector2(0, 26))
			run.use_feature()
		"boon":
			Boons.apply(run, argument)
			banishing = false
			if run.mode != "arena":
				run.leave_floor()
		"reroll":
			# The coin price grows with every roll bought for coins, not for gems.
			if _pay(reroll_price()):
				run.rerolls += 1
			elif not Store.spend(REROLL_GEMS):
				Sound.play("error")
				return "Boon"
			run.boon_offer = {}
			boons()
			Sound.play("buy")
			return "Boon"
		"restock":
			# Once in a room.
			var cell: Dictionary = run.cells[run.at]
			if not cell.get("restocked", false) and Store.spend(REROLL_GEMS):
				cell["restocked"] = true
				cell.erase("offers")
				cell.erase("item_sold")
				cell.erase("arms_sold")
				offers()
				Sound.play("buy")
			else:
				Sound.play("error")
		"banishing":
			banishing = not banishing and run.coins >= banish_price()
			if not banishing and run.coins < banish_price():
				Sound.play("error")
			return "Boon"
		"banish":
			var picks: Array = boons()
			var slot := picks.find(argument)
			if slot >= 0 and _pay(banish_price()):
				run.banished.append(argument)
				var next := _roll_boon(picks)
				if next == "":
					picks.remove_at(slot)
				else:
					picks[slot] = next
				Sound.play("buy")
			banishing = false
			return "Boon"
		"free":
			var who := prisoner()
			if run.cells[run.at].get("used", false):
				return ""
			match who:
				"smith":
					run.weapon_level += 1
					Sound.play("block")
				"scout":
					run.keys += 1
					_reveal()
				_:
					run.favours.append(who)
			run.use_feature()
			if run._cage:
				run._cage.open()
			run.toast(Captives.ALL[who]["thanks"])
			run.farewell_captive()
		"mystic":
			if run._feature:
				run.impact(run._feature.position, 96.0, Color("c9a2ff"), {"hold": 0.6}, 1.0)
			match run.cells[run.at].get("spirit", "orb"):
				"orb":
					hero.max_hp = roundf(hero.max_hp * 0.67)
					hero.hp = minf(hero.hp, hero.max_hp)
					run.damage_bonus *= 2.0
				"phoenix":
					run.second_life = true
				"cat":
					run.half_price = true
					run.coins += 100
				"tree":
					hero.max_hp = roundf(hero.max_hp * 1.5)
					run.rooted = true
					hero.heal(hero.max_hp)
				"seraph":
					hero.block_time = 5.0 if hero.block_time <= 0 else minf(hero.block_time, 5.0)
			run.use_feature()
		"pact":
			if run.pact.spot() != null:
				run.pact.accept(argument)
		"curse":
			run.accept_curse()
		"secret":
			run.coins += 40
			run.use_feature()
			_clear_feature()
		"take":
			Meta.count("chests")
			Meta.discover("weapons", argument)
			_equip(argument)
			run.use_feature()
	return ""


func _reveal() -> void:
	for cell: Vector2i in run.cells:
		run.cells[cell]["visited"] = true
	run._map.keys = run.keys
	run._map.show_map(run.cells, run.at)


## The room screens can also be opened from the test list, with nothing in the room.
func _clear_feature() -> void:
	if run._feature:
		run._feature.hide()


## A merchant patches the hero up only once.
func _healed() -> bool:
	return run.cells[run.at].get("healed", false)


func _equip(weapon: String, aside := Vector2.ZERO) -> void:
	var dropped: String = run._hero.give(weapon)
	if dropped != "":
		run.loot.drop_weapon(dropped, run._hero.position + aside)


## A price with the difficulty's markup.
func cost(base: int) -> int:
	return roundi(base * Difficulty.prices(run.difficulty if run else 0) * (0.5 if run and run.half_price else 1.0))


## A price at a stall, lower when its keeper owes the hero a favour.
func trade(base: int) -> int:
	return cost(roundi(base * (1.0 - Captives.DISCOUNT)) if owed() else base)


func owed() -> bool:
	return run and run.cells[run.at].get("favour", false)


## Who is locked up in this room; the test list opens the screen with nobody there.
func prisoner() -> String:
	var who: String = run.cells[run.at].get("who", "") if run else ""
	if who != "":
		return who
	var waiting := Captives.waiting(run.favours if run else [])
	return waiting[0] if not waiting.is_empty() else "merchant"


func _pay(price: int) -> bool:
	if int(run.coins) < price:
		return false
	run.coins -= price
	return true


## The goods on the counter of this room, by slot: three weapons, an item and healing at the
## merchant's, three brews at the alchemist's.
func wares() -> Array:
	var cell: Dictionary = run.cells[run.at]
	var list := []
	if cell["type"] == "alchemist":
		var gone: Array = cell.get("brews_sold", [])
		for brew: Array in [["it-pot-02", "Health potion", "Restores %d HP at once" % POTION_HEALS, POTION_PRICE],
				["it-pot-05", "Energy potion", "Refills all energy at once", ELIXIR_PRICE],
				["it-pot-13", "Vital tonic", "+%d max HP until the run ends" % TONIC_GIVES, TONIC_PRICE]]:
			list.append({"id": brew[0], "name": brew[1], "text": brew[2], "price": trade(brew[3]), "sold": list.size() in gone,
				"rarity": "rare" if brew[0] == "it-pot-13" else "common"})
		return list
	for weapon: String in offers():
		var rarity: String = Data.weapons[weapon]["rarity"]
		list.append({"id": weapon, "name": _name(weapon), "text": "", "price": trade(WEAPON_PRICE[rarity]),
			"sold": list.size() in cell.get("arms_sold", []), "rarity": rarity})
	var item: Dictionary = Data.items[item_offer()]
	list.append({"id": item_offer(), "name": item["name"], "text": run.loot.describe(item_offer()),
		"price": trade(ITEM_PRICE[item["rarity"]]), "sold": cell.get("item_sold", false), "rarity": item["rarity"]})
	list.append({"id": "it-pot-03", "name": "Healing", "text": "Restores half of your health", "price": trade(HEAL_PRICE),
		"sold": _healed(), "rarity": "common"})
	return list


func _smith_price() -> int:
	return cost(SMITH_PRICE + 35 * run.weapon_level)


func _name(weapon: String) -> String:
	return Data.weapons[weapon]["name"]


func _data(title: String, lines: Array, buttons: Array, sprite: String) -> Dictionary:
	return {"title": title, "lines": lines, "buttons": buttons, "sprite": sprite, "popup": false}
