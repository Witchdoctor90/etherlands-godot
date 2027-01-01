extends SceneTree
## The Keeper's Oath, and the ranks of the altar that have no end.

var _errors := 0


func _initialize() -> void:
	_go()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _go() -> void:
	var app: Node = load("res://scenes/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var save: Node = root.get_node("SaveGame")
	var store: Node = root.get_node("Store")
	var Altar: GDScript = load("res://game/altar.gd")
	var Skins: GDScript = load("res://game/skins.gd")
	var Meta: GDScript = load("res://game/meta.gd")
	var token := {"product_ids": ["keepers_oath"], "purchase_state": 1, "purchase_token": "t", "is_acknowledged": true}
	store.set_oath(false)
	Skins.wear("knight", "oath")
	_check(Skins.worn("knight") == "", "the colour is not for everyone")
	store._on_purchases({"response_code": 0, "purchases": [token]})
	_check(store.oath, "bought")
	store.load_account()
	_check(store.oath, "kept on the disk")
	store._on_owned({"response_code": 2, "purchases": []})
	_check(store.oath, "no answer takes nothing away")
	Skins.wear("knight", "oath")
	_check(Skins.worn("knight") == "oath" and Skins.title("knight") == "Keeper", "its colour")
	save.data["essence"] = 0
	app._result = {"run_id": "oath-test", "won": false, "essence": 100, "mode": "", "xp": 0, "kills": 0, "depth": 11, "reached": 11, "bosses": 0, "seconds": 60, "run_coins": 0, "best_combo": 0, "floor": "1-1", "hero": "knight"}
	app._bank()
	_check(save.data["essence"] == 125, "a quarter more by itself: %d" % save.data["essence"])
	_check(app._result["doubled"], "and no ad is offered for it")
	Meta.daily()["gift"] = false
	var gems: int = store.gems
	app._watch_ad("gift")
	_check(store.gems == gems + 5 and Meta.daily()["gift"], "the gift without an ad")
	store._on_owned({"response_code": 0, "purchases": []})
	_check(not store.oath and Skins.worn("knight") == "", "paid back: gone")

	save.data["altar"] = {}
	save.data["essence"] = 100000
	_check(Altar.price(Altar.DEEP) == 0 and not Altar.buy(Altar.DEEP), "the deep is closed")
	for id: String in Altar.NODES:
		while Altar.buy(id):
			pass
	_check(Altar.full() and Altar.price(Altar.DEEP) == 1000, "and opens under a full altar")
	for i in 12:
		_check(Altar.buy(Altar.DEEP), "rank after rank")
	_check(Altar.price(Altar.DEEP) == 2200 and is_equal_approx(Altar.deep(), 0.06), "dearer each time")
	for id: String in ["Altar", "GemStore", "SeasonPass", "Skins"]:
		if app.screens.has(id) or ResourceLoader.exists("res://ui/design/%s.json" % id):
			app.open(id)
			await process_frame
	print("oath: errors=%d" % _errors)
	quit(mini(_errors, 1))
