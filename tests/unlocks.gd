extends SceneTree
## What can turn up grows with play; the journal keeps what happened.

var _errors := 0
var _frame := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false
	var save: Node = root.get_node("SaveGame")
	var data: Node = root.get_node("Data")
	var Unlocks: GDScript = load("res://game/unlocks.gd")
	var Journal: GDScript = load("res://game/journal.gd")
	save.data["total_kills"] = 0
	save.data["wins"] = 0
	save.data["stats"] = {}
	var start: int = Unlocks.weapons().size()
	for rarity: String in ["common", "rare", "epic", "legend"]:
		_check(not Unlocks.weapons(rarity).is_empty(), "something of every rarity at the start: " + rarity)
		print(rarity, " open at start: ", Unlocks.weapons(rarity).size())
	for row: Dictionary in data.heroes.values():
		_check(Unlocks.weapon_open(row["weapon"]), "hero weapon open " + row["weapon"])
	_check(not Unlocks.boon_open("twin") and Unlocks.boon_open("skin"), "strong powers wait")
	var sizes: Array = []
	for i in Unlocks.STEPS.size():
		var size: int = Unlocks.pack(i).size()
		if Unlocks.STEPS[i][2] == "":
			sizes.append(size)
			_check(size >= 3 and size <= 6, "pack size %d at %d" % [size, i])
		else:
			_check(size == 0, "a power step brings no weapons")
	print("packs: ", sizes)
	_check(Unlocks.fresh().is_empty() and Unlocks.next().begins_with("Defeat a boss"), "nothing yet: " + Unlocks.next())
	save.data["stats"] = {"bosses": 1}
	_check(Unlocks.fresh() == [0] and Unlocks.fresh().is_empty(), "told once")
	_check(Unlocks.weapons().size() == start + Unlocks.pack(0).size(), "the first pack joined")
	save.data["stats"] = {"bosses": 500}
	save.data["total_kills"] = 100000
	save.data["wins"] = 100
	_check(Unlocks.weapons().size() == data.weapons.size() and Unlocks.next() == "", "all open in the end")
	DirAccess.remove_absolute(Journal.PATH)
	Journal.write("run", {"seconds": 5})
	Journal.write("buy", {"what": "altar"})
	_check(Journal.runs() == 1 and Journal.text().split("\n", false).size() == 2, "journal lines")
	for i in 700:
		Journal.write("run", {"pad": "x".repeat(300)})
	_check(Journal.text().length() <= Journal.LIMIT and JSON.parse_string(Journal.text().get_slice("\n", 0)) is Dictionary, "journal is cut at whole lines")
	DirAccess.remove_absolute(Journal.PATH)
	print("unlocks: errors=%d" % _errors)
	quit(1 if _errors > 0 else 0)
	return true
