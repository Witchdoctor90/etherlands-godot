extends SceneTree
## What gems buy: looks of the heroes, a new roll of powers, a merchant's new goods.

var _frame := 0
var _errors := 0
var _app: Node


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
	var store: Node = root.get_node("Store")
	var data: Node = root.get_node("Data")
	match _frame:
		3:
			var Skins: GDScript = load("res://game/skins.gd")
			var Sprites: GDScript = load("res://scripts/sprite_library.gd")
			save.data.erase("looks")
			save.data.erase("looks_owned")
			save.data["intro_seen"] = true
			store.spend(store.gems)
			for hero: String in data.heroes:
				for look: String in Skins.LOOKS:
					for anim: String in ["idle", "run", "dodge", "death", "ability", "attack", "shoot", "hit", "revive"]:
						_check(not Sprites.entry(Skins.sprite(hero, anim, look)).is_empty(), "picture " + Skins.sprite(hero, anim, look))
			_check(not Skins.buy_look("knight", "skin2"), "no gems, no look")
			Skins.wear_look("knight", "skin2")
			_check(Skins.look("knight") == "", "not owned, not worn")
			store.add(200)
			_app.open_lobby()
			_app.open("Wardrobe")
			_app.act("@look:skin2")
			_check(store.gems == 200 and Skins.look("knight") == "", "the first tap only shows it")
			_app.act("@look:skin2")
			_check(store.gems == 50 and Skins.look("knight") == "skin2", "the second buys it")
			_app.act("@look:skin2")
			_check(Skins.look("knight") == "" and store.gems == 50, "taken off again")
			_app.act("@look:skin2")
			_check(Skins.look("knight") == "skin2" and store.gems == 50, "put on free")
			_app.resume()
			_app.act("@run")
		30:
			var run: Node = _app.run
			store.add(60 - store.gems)
			run.coins = 0.0
			run.cells[run.at]["type"] = "merchant"
			var before: Array = _app.services.offers().duplicate()
			_app.services.act("restock", "")
			_check(store.gems == 55 and _app.services.offers() != before, "new goods for gems")
			_app.services.act("restock", "")
			_check(store.gems == 55, "only once in a room")
			var powers: Array = _app.services.boons().duplicate()
			_check(_app.services.act("reroll", "") == "Boon" and store.gems == 50 and run.rerolls == 0, "gems when coins are short")
			_check(_app.services.boons() != powers, "other powers")
			run.coins = 500.0
			_app.services.act("reroll", "")
			_check(store.gems == 50 and run.rerolls == 1 and run.coins < 500, "coins first")
			print("gems: errors=%d" % _errors)
			quit(1 if _errors > 0 else 0)
	return false
