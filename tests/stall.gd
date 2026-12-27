extends SceneTree
## godot --headless --fixed-fps 60 -s tests/stall.gd : the stalls of the merchant and the
## alchemist sell without a screen, only to those who can pay, and remember what is gone.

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


func _open(type: String) -> void:
	var run: Node = _app.run
	run.cells[run.at].merge({"type": type, "used": false, "plan": "open", "cleared": true}, true)
	run._enter(run.at, Vector2i.ZERO)


func _stand(slot: int) -> void:
	_app.run.hero().position = _app.run._stall.PLACE + Vector2(_app.run._stall._slots[slot], 14)
	_app.run._update_focus()


func _process(_delta: float) -> bool:
	_frame += 1
	var run: Node = _app.run
	var store: Node = root.get_node("Store")
	match _frame:
		3:
			root.get_node("SaveGame").data["intro_seen"] = true
			_app.act("@run")
		20:
			_open("merchant")
		40:
			var hero: Node2D = run.hero()
			var goods: Array = run.services.wares()
			_check(goods.size() == 5 and run._stall._goods.all(func(ware: Node) -> bool: return ware.visible), "five wares lie on the counter")
			_check(run._room.blocked(run._stall.PLACE + Vector2(0, -20)) and not run._room.blocked(hero.position), "the counter is solid, the hero is before it")
			run.coins = float(goods[0]["price"] - 1)
			_stand(0)
			_check(run._focus.get("kind") == "ware" and run._focus["poor"] and "NEED 1 MORE" == run._focus["say"], "the price is told: %s" % run._focus)
			var held: String = hero.weapon["id"]
			run.use()
			_check(hero.weapon["id"] == held and run.coins == goods[0]["price"] - 1, "a light purse buys nothing")
			run.coins = 1000.0
			_stand(0)
			_check(run.inspected()["id"] == goods[0]["id"], "the card shows the ware")
			run.use()
			_check(hero.weapon["id"] == goods[0]["id"] and run.coins == 1000 - goods[0]["price"], "the weapon is in hand and paid")
			_check(_app.stack.is_empty(), "no screen opens")
			_stand(0)
			_check(run._focus.get("slot", -1) != 0, "nothing left in that slot")
			hero.hp = hero.max_hp
			_stand(4)
			run.use()
			_check(not run.services.wares()[4]["sold"], "healing is not sold to the unhurt")
			hero.hp = 1.0
			_stand(4)
			run.use()
			_check(hero.hp > 1.0 and run.services.wares()[4]["sold"], "healing")
			_open("merchant")
		60:
			_check(run.services.wares()[0]["sold"] and not run._stall._goods[0].visible, "sold goods do not come back")
			store.add(10 - store.gems)
			run.hero().position = run._stall._crate.position + Vector2(0, 10)
			run._update_focus()
			run.use()
			_check(store.gems == 10, "gems are asked for twice")
			run._update_focus()
			run.use()
			_check(store.gems == 5 and not run.services.wares()[0]["sold"], "new goods")
			run._update_focus()
			_check(run._focus.get("kind", "") != "restock", "only once")
			_open("alchemist")
		80:
			var hero: Node2D = run.hero()
			run.coins = 1000.0
			_check(run.services.wares().size() == 3, "three brews")
			var most: float = hero.max_hp
			_stand(2)
			run.use()
			_check(hero.max_hp == most + 10 and run.coins == 910, "a tonic")
			hero.energy = 0.0
			_stand(1)
			run.use()
			_check(hero.energy == hero.max_energy, "energy")
			_open("chest")
		100:
			_check(run._stall == null and run.marked().has(run._feature), "a chest is marked")
			var chest: Node2D = run._large("it-chest-wood", Vector2(60, 180))
			run._chests.append([chest, "wood"])
			run._update_focus()
			_check(run.marked().has(chest), "so is a small one")
			run._chests.clear()
			run._update_focus()
			_check(not run.marked().has(chest) and not chest.has_meta(&"beacon"), "until it is opened")
			print("stall: errors=%d" % _errors)
			quit(1 if _errors > 0 else 0)
	return false
