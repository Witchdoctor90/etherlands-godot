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
const SMITH_PRICE := 75
const SPIRIT_OFFERS := {"orb": ["STRANGE ORB", "Trade 20% of your health for +30% damage?"],
	"phoenix": ["THE PHOENIX", "Rise once more when you fall."],
	"cat": ["THE LUCKY CAT", "+30% coins and 25 coins now."],
	"tree": ["THE OLD TREE", "+12 max HP and full healing."],
	"seraph": ["THE SERAPH", "A blessed shield blocks a hit every 10 s."]}
const WEAPON_PRICE := {"common": 90, "rare": 120, "epic": 150, "legend": 180}
const ITEM_PRICE := {"common": 70, "rare": 100, "epic": 140, "legend": 200}

var run: Node
var _selected := ""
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
		"MerchantGreet":
			return _data("OLD MERCHANT", ["Rare goods, rarer prices."], [["Browse wares", "MerchantRoom"], ["Leave", "@resume"]], "por-folk-merchant")
		"MerchantRoom":
			var buttons := []
			for weapon: String in offers():
				buttons.append(["%s  %d" % [_name(weapon), _price(weapon)], "@do:inspect:" + weapon])
			var item := item_offer()
			if not run.cells[run.at].get("item_sold", false):
				buttons.append(["%s (%s)  %d" % [Data.items[item]["name"], run.loot.describe(item), trade(ITEM_PRICE[Data.items[item]["rarity"]])], "@do:buyitem"])
			if not _healed():
				buttons.append(["Heal 50%%  %d" % trade(HEAL_PRICE), "@do:heal"])
			if not run.cells[run.at].get("restocked", false):
				buttons.append(["New goods  %d gems" % REROLL_GEMS, "@do:restock"])
			buttons.append(["Leave", "@resume"])
			return _data("MERCHANT", ["Coins: %d" % coins], buttons, "por-folk-merchant")
		"MerchantItem":
			if _selected.is_empty():
				return {}
			if Data.items.has(_selected):
				return _data(Data.items[_selected]["name"], [run.loot.describe(_selected), "Coins: %d" % coins],
					[["Buy  %d" % trade(ITEM_PRICE[Data.items[_selected]["rarity"]]), "@do:buyitem"], ["Back", "@back"]], _selected)
			var row := Data.weapon(_selected)
			var effect: String = "" if row["status"] == "" else "   inflicts " + row["status"]
			return _data(_name(_selected), ["%s %s   damage %d x %d, %.1f per second%s" % [String(row["rarity"]).capitalize(), ("%s %s" % [row["element"], row["title"]]).strip_edges().to_lower(), int(row["damage"]), int(row["pellets"]), row["rate"], effect], "Coins: %d" % coins],
				[["Buy  %d" % _price(_selected), "@do:buy"], ["Back", "@back"]], _selected)
		"SmithRoom":
			return _data("BLACKSMITH", ["%s +%d to +%d: +15%% damage" % [_name(run._hero.weapon["id"]), run.weapon_level, run.weapon_level + 1], "Coins: %d" % coins],
				[["Upgrade  %d" % _smith_price(), "@do:upgrade"], ["Leave", "@resume"]], "por-folk-smith")
		"AlchemistRoom":
			return _data("ALCHEMIST", ["One potion, restores 25 HP.", "HP %d / %d   Coins: %d" % [int(run._hero.hp), int(run._hero.max_hp), coins]],
				[["Drink  %d" % cost(POTION_PRICE), "@do:potion"], ["Leave", "@resume"]], "por-folk-alch")
		"Oracle":
			return _data("THE ORACLE SPEAKS", ["Choose one blessing for this run."],
				[["+18 max HP", "@do:bless:hp"], ["+20% damage", "@do:bless:damage"], ["Reveal map", "@do:bless:map"], ["Decline", "@resume"]], "por-myst-oracle")
		"Captive":
			var held: Dictionary = Captives.ALL[prisoner()]
			return _data(held["title"], [held["plea"]], [["Set free", "@do:free"], ["Leave", "@resume"]], held["portrait"])
		"Mystic":
			var spirit: String = run.cells[run.at].get("spirit", "orb")
			var offer: Array = SPIRIT_OFFERS[spirit]
			return _data(offer[0], [offer[1]], [["Accept", "@do:mystic"], ["Leave", "@resume"]], "por-myst-" + spirit)
		"Bets":
			var bets := []
			for bet: String in run.pact.offers():
				bets.append([run.pact.words(bet), "@do:pact:" + bet])
			return _data("PLACE YOUR BET", ["Lose, and the bookie takes as much essence as you stood to win."], bets + [["Not now", "@resume"]], "por-bookie")
		"CurseOffer":
			return _data("CURSE", ["A gift with a price."], [["Accept", "@do:curse"], ["Decline", "@resume"]], "ic-curse-01")
		"Secret":
			return _data("SECRET STASH", ["A pile of forgotten coins."], [["Take 80 coins", "@do:secret"]], "it-coin-gold")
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
		elif command == "potion":
			Meta.count("potions")
		elif command in ["bless", "mystic"]:
			Meta.count("blessings")
		elif command == "free":
			Meta.count("captives")
	if next == "MerchantBroke":
		Sound.play("error")
	elif command in ["buy", "buyitem", "heal", "upgrade"]:
		Sound.play("buy")
	elif command in ["potion", "elixir"]:
		Sound.play("potion")
	elif command in ["mystic", "bless", "free", "boon"]:
		Sound.play("curse" if command == "mystic" else "holy")
	return next


func _act(command: String, argument: String) -> String:
	var hero: Node = run._hero
	match command:
		"inspect":
			_selected = argument
			return "MerchantItem"
		"buy":
			if not _pay(_price(_selected)):
				return "MerchantBroke"
			_equip(_selected)
			run.use_feature()
			return "MerchantBought"
		"item":
			Meta.count("chests")
			run.loot.apply(item_offer())
			run.use_feature()
		"buyitem":
			if run.cells[run.at].get("item_sold", false):
				return ""
			if not _pay(trade(ITEM_PRICE[Data.items[item_offer()]["rarity"]])):
				return "MerchantBroke"
			run.loot.apply(item_offer())
			run.cells[run.at]["item_sold"] = true
			return "MerchantRoom"
		"heal":
			if _healed():
				return ""
			if not _pay(trade(HEAL_PRICE)):
				return "MerchantBroke"
			hero.heal(hero.max_hp * 0.5)
			run.cells[run.at]["healed"] = true
			return "MerchantRoom"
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
		"elixir":
			if not _pay(cost(55)):
				return "MerchantBroke"
			hero.energy = hero.max_energy
			run.use_feature()
		"potion":
			if not _pay(cost(POTION_PRICE)):
				return "MerchantBroke"
			hero.heal(25)
			run.use_feature()
		"bless":
			if argument == "hp":
				hero.max_hp += 18
				hero.heal(18)
			elif argument == "damage":
				run.damage_bonus *= 1.2
			else:
				for cell: Vector2i in run.cells:
					run.cells[cell]["visited"] = true
				run._map.show_map(run.cells, run.at)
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
				cell["item_sold"] = false
				_selected = ""
				offers()
				Sound.play("buy")
			else:
				Sound.play("error")
			return "MerchantRoom"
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
			if who in run.freed:
				return ""
			run.freed.append(who)
			if who == "smith":
				run.weapon_level += 1
			run.use_feature()
			# They step out of the cage and fall in behind the hero.
			var cell_at: Vector2 = run._feature.position if run._feature else run._hero.position
			run._join(who, cell_at)
			if run._cage:
				run._cage.open()
			run.toast(Captives.ALL[who]["thanks"])
			_clear_feature()
		"mystic":
			if run._feature:
				run.impact(run._feature.position, 96.0, Color("c9a2ff"), {"hold": 0.6}, 1.0)
			match run.cells[run.at].get("spirit", "orb"):
				"orb":
					hero.hp = maxf(hero.hp - hero.max_hp * 0.2, 1)
					run.damage_bonus *= 1.3
				"phoenix":
					run.second_life = true
				"cat":
					hero.greed += 0.3
					run.coins += 25
				"tree":
					hero.max_hp += 12
					hero.heal(hero.max_hp)
				"seraph":
					hero.block_time = 10.0 if hero.block_time <= 0 else minf(hero.block_time, 10.0)
			run.use_feature()
		"pact":
			if run.pact.spot() != null:
				run.pact.accept(argument)
		"curse":
			run.accept_curse()
		"secret":
			run.coins += 80
			run.use_feature()
			_clear_feature()
		"take":
			Meta.count("chests")
			Meta.discover("weapons", argument)
			_equip(argument)
			run.use_feature()
	return ""


## The room screens can also be opened from the test list, with nothing in the room.
func _clear_feature() -> void:
	if run._feature:
		run._feature.hide()


## A merchant patches the hero up only once.
func _healed() -> bool:
	return run.cells[run.at].get("healed", false)


func _equip(weapon: String) -> void:
	var dropped: String = run._hero.give(weapon)
	if dropped != "":
		run.loot.drop_weapon(dropped, run._hero.position)


## A price with the difficulty's markup.
func cost(base: int) -> int:
	return roundi(base * Difficulty.prices(run.difficulty if run else 0))


## A price of the merchant's, lower once one of them owes the hero.
func trade(base: int) -> int:
	return cost(roundi(base * (1.0 - Captives.DISCOUNT)) if run and "merchant" in run.freed else base)


## Who is locked up in this room; the test list opens the screen with nobody there.
func prisoner() -> String:
	var who: String = run.cells[run.at].get("who", "") if run else ""
	if who != "":
		return who
	var waiting := Captives.waiting(run.freed if run else [])
	return waiting[0] if not waiting.is_empty() else "merchant"


func _pay(price: int) -> bool:
	if int(run.coins) < price:
		return false
	run.coins -= price
	return true


func _price(weapon: String) -> int:
	return trade(WEAPON_PRICE[Data.weapons[weapon]["rarity"]])


func _smith_price() -> int:
	return cost(SMITH_PRICE + 35 * run.weapon_level)


func _name(weapon: String) -> String:
	return Data.weapons[weapon]["name"]


func _data(title: String, lines: Array, buttons: Array, sprite: String) -> Dictionary:
	return {"title": title, "lines": lines, "buttons": buttons, "sprite": sprite, "popup": false}
