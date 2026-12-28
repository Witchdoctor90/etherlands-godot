extends SceneTree
## Every purchase and blessing of the special rooms changes the run as promised.

const Save := preload("res://autoload/save_game.gd")
var _frame := 0
var _errors := 0
var _app: Node


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_app.act("@run")
	if _frame < 10:
		return false
	var run: Node = _app.run
	var shop: RefCounted = _app.services
	var hero: Node = run._hero

	var here: Dictionary = run.cells[run.at]
	var was: String = here["type"]
	here["type"] = "alchemist"
	run.coins = 0
	_check(shop.act("brew", "0") == "MerchantBroke", "no coins, no potion")
	run.coins = 1000
	hero.hp = 10
	shop.act("brew", "0")
	shop.act("brew", "0")
	_check(hero.hp == 28 and run.coins == 960, "potion heals 18 for 40, once")
	var most: float = hero.max_hp
	shop.act("brew", "2")
	_check(hero.max_hp == most + 8 and run.coins == 870, "a tonic stays")
	hero.max_hp = most
	run.coins = 960
	here["type"] = was
	hero.hp = 10
	shop.act("buy", "4")
	_check(hero.hp == 10 + hero.max_hp * 0.5 and run.coins == 915, "merchant heals half")
	shop.act("buy", "4")
	_check(hero.hp == 10 + hero.max_hp * 0.5 and run.coins == 915, "merchant heals only once")
	var weapon: String = shop.offers()[0]
	_check(shop.offers().size() == 3, "three offers")
	var before_buying: int = run.coins
	_check(shop.act("buy", "0") == "" and hero.weapon["id"] == weapon and run.coins == before_buying - shop.wares()[0]["price"], "bought weapon is equipped")
	shop.act("buy", "0")
	_check(run.coins == before_buying - shop.wares()[0]["price"], "a weapon is sold once")
	_check(shop.act("upgrade", "") == "SmithDone" and run.weapon_level == 1, "smith upgrades")
	shop.act("bless", "hp")
	_check(hero.max_hp == 78, "blessing adds health")
	shop.act("bless", "damage")
	shop.act("mystic", "")
	_check(is_equal_approx(run.damage_bonus, 1.5 * 2.0) and hero.max_hp == 52, "damage bonuses stack")
	shop.act("bless", "weapon")
	_check(run.loot.arms.size() == 1 and root.get_node("Data").weapons[run.loot.arms[0][1]]["rarity"] == "legend", "the oracle gives a legendary weapon")
	run.loot.discard_arms()
	# The merchant's counter never holds one, however deep.
	var stand: String = run.cells[run.at]["type"]
	run.floor_number = 5
	run.cells[run.at]["type"] = "merchant"
	for i in 60:
		run.cells[run.at].erase("offers")
		_check(shop.offers().all(func(id: String) -> bool: return root.get_node("Data").weapons[id]["rarity"] != "legend"), "no legendary weapon is sold")
	run.floor_number = 1
	run.cells[run.at]["type"] = stand
	run.cells[run.at].erase("offers")
	var before: float = run.coins
	shop.act("secret", "")
	_check(run.coins == before + 40, "stash pays")
	shop.act("take", shop.offers()[1])
	_check(run.weapon_level == 0, "a new weapon starts unupgraded")
	for id in ["SmithRoom", "Oracle", "Captive", "Mystic", "Secret", "FloorChest"]:
		_check(not shop.screen(id).is_empty(), "screen " + id)

	# Four prisoners: each pays once and nobody walks along.
	var info: Dictionary = run.cells[run.at]
	var dear: int = shop.trade(100)
	var level: int = run.weapon_level
	var keys: int = run.keys
	for who: String in ["merchant", "smith", "alchemist", "scout"]:
		info["who"] = who
		info["used"] = false
		_check(not shop.screen("Captive").is_empty(), "prisoner " + who)
		shop.act("free", "")
		shop.act("free", "")
	_check(run.favours == ["merchant", "alchemist"], "two owe a favour: %s" % [run.favours])
	_check(run.weapon_level == level + 1, "the smith tempers once")
	_check(run.keys == keys + 1, "the scout gives one key")
	_check(shop.trade(100) == dear, "no discount away from their stalls")
	hero.hp = 10
	run.stage = 1
	run.spirit_met = false
	_check(not range(500).any(func(_i: int) -> bool: return run._meets_spirit()), "no spirit takes the room promised to the alchemist")
	run._new_stage()
	_check(hero.hp == 10, "nobody mends any more")
	var stalls: Array = run.cells.keys().filter(func(cell: Vector2i) -> bool: return run.cells[cell]["type"] == "alchemist")
	_check(not stalls.is_empty(), "the alchemist opens on the next floor")
	for who: String in ["alchemist", "merchant"]:
		run.cells[run.at].merge({"type": who, "plan": "open"}, true)
		run._enter(run.at, Vector2i.ZERO)
		_check(not who in run.favours and shop.trade(100) == roundi(dear * 0.7), "%s gives the discount" % who)
		run.cells[run.at].erase("favour")
	run._enter(run.at, Vector2i.ZERO)
	_check(shop.trade(100) == dear, "and only once")

	# Three different powers, and each one does what it says.
	var powers: Array = shop.boons()
	_check(powers.size() == 3 and not shop.screen("Boon").is_empty(), "three powers offered")
	var Boons := load("res://game/boons.gd")
	var health: float = hero.max_hp
	Boons.apply(run, "skin")
	_check(hero.max_hp == health + 17 and hero.hp == hero.max_hp, "stone skin")
	Boons.apply(run, "siphon")
	_check(hero.energy_scale == 0.5, "siphon halves the cost")
	var bonus: float = run.damage_bonus
	Boons.apply(run, "fury")
	_check(is_equal_approx(run.damage_bonus, bonus * 1.25), "fury adds damage")

	# Rolling anew and striking out cost coins, and dearer each roll.
	run.coins = 1000.0
	run.boon_offer = {}
	var first: Array = shop.boons().duplicate()
	var price: int = shop.reroll_price()
	shop.act("reroll", "")
	_check(run.coins == 1000 - price and shop.reroll_price() > price and shop.boons().size() == 3, "reroll is paid and dearer next time")
	var gone: String = shop.boons()[0]
	shop.act("banishing", "")
	shop.act("banish", gone)
	_check(run.banished == [gone] and not shop.boons().has(gone) and shop.boons().size() == 3, "a struck power is replaced")
	for i in 20:
		shop.act("reroll", "")
		run.coins = 1000.0
		_check(not shop.boons().has(gone), "and never comes back")
	run.coins = 0.0
	first = shop.boons().duplicate()
	shop.act("reroll", "")
	_check(shop.boons() == first and run.coins == 0, "nothing without coins")
	# Powers come from floor bosses alone: nothing else opens the choice.
	var screens: Dictionary = load("res://game/game.gd").SCREENS
	_check(not "Boon" in screens.values(), "no room offers a power")
	var floors := preload("res://game/floor_gen.gd")
	var dice := RandomNumberGenerator.new()
	for stage in [1, 2]:
		var made: Dictionary = floors.generate(dice, stage)
		var altars := made.values().filter(func(cell: Dictionary) -> bool: return cell["type"] == "altar").size()
		var fights := made.values().filter(func(cell: Dictionary) -> bool: return cell["type"] == "fight").size()
		_check(altars == (1 if stage == 1 else 0) and fights == 4, "one altar a floor, stage %d: %d altars %d fights" % [stage, altars, fights])

	# The back button closes a room screen and resumes the run.
	_app._on_interact("Oracle")
	_app._go_back()
	_check(_app.stack.is_empty() and run.visible, "back leaves the room screen")
	# It must not bring a finished run back.
	_app._on_finished(false)
	_app._go_back()
	_check(_app.current() == "RunDefeat", "back keeps the defeat screen")

	_check(Save.level_for(0) == 1 and Save.level_for(250) == 2 and Save.level_for(750) == 3, "level costs")
	print("services: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true


func _check(condition: bool, what: String) -> void:
	if not condition:
		_errors += 1
		printerr("FAILED: " + what)
