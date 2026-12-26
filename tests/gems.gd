extends SceneTree
## What gems buy: a new roll of powers, a merchant's new goods.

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
			save.data["intro_seen"] = true
			store.spend(store.gems)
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
