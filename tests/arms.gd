extends SceneTree
## godot --headless --fixed-fps 60 -s tests/arms.gd : weapons for the next run are owned, not only chosen.

var _app: Node
var _frame := 0
var _errors := 0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_play()
		print("arms: errors=%d" % _errors)
		quit(1 if _errors > 0 else 0)
	return false


func _play() -> void:
	var save: Node = root.get_node("SaveGame")
	var data: Node = root.get_node("Data")
	var Meta: GDScript = load("res://game/meta.gd")
	save.data["intro_seen"] = true
	save.data["tutorial_seen"] = true
	save.data["hero"] = "knight"
	var own: String = data.heroes["knight"]["weapon"]
	var guns: Array = data.weapons.keys().filter(func(id: String) -> bool: return data.weapons[id]["rarity"] == "epic")
	var gun: String = guns[0]
	var forged: String = guns[1]
	# An older save knew only the choice.
	save.data.erase("gifts")
	save.data["next_weapon"] = gun
	_check(Meta.gifts() == [gun], "the gift of an older save is kept")
	_app.open("Loadout")
	_app.act("@weapon_pick:" + own)
	_check(Meta.start_weapon("knight") == own, "the pistol is chosen")
	_check(Meta.start_weapons("knight").has(gun), "the gun waits all the same")
	_app.act("@weapon_pick:" + gun)
	_check(Meta.start_weapon("knight") == gun, "and can be taken again")
	_app.act("@hero:mage")
	_app.act("@hero:knight")
	_check(Meta.start_weapons("knight").has(gun), "another hero does not lose it")
	Meta.section("blueprints")[forged] = false
	save.data["essence"] = 9000
	_app.act("@forge:" + forged)
	_check(Meta.start_weapon("knight") == gun, "forging leaves the gift chosen")
	_check(Meta.start_weapons("knight") == [own, gun, forged], "all three are there: %s" % [Meta.start_weapons("knight")])
	_check(not Meta.choose_weapon("knight", guns[5]), "what is not owned cannot be chosen")
	_app.act("@weapon_pick:" + forged)
	_app.act("@run")
	_check(_app.run.hero().weapon["id"] == forged and Meta.gifts() == [gun], "a run with the forged one costs no gift")
	_app.open_menu()
	_app.act("@weapon_pick:" + gun)
	_app.act("@run")
	_check(_app.run.hero().weapon["id"] == gun and Meta.gifts().is_empty(), "a run with the gift spends it")
	_app.open_menu()
	_check(Meta.start_weapon("knight") == forged, "back to the last lasting one")
	for id: String in [guns[2], guns[3], guns[4], guns[4]]:
		Meta.gift(id)
	_check(Meta.start_weapon("knight") == guns[4] and Meta.start_weapons("knight").size() == 5, "gifts add up")
	_app.open("Loadout")
	_app.act("@page:arms:1")
	Meta.spend_gift("knight")
	_check(Meta.gifts().count(guns[4]) == 1, "one of two is spent")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)
