extends SceneTree
## The layers between runs: prices add up to the plan and buying them changes the hero.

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
	var Altar: GDScript = load("res://game/altar.gd")
	var Talents: GDScript = load("res://game/talents.gd")
	var Meta: GDScript = load("res://game/meta.gd")
	var Hero: GDScript = load("res://game/hero.gd")
	for id: String in ["knight", "mage", "archer", "rogue", "priest", "engineer"]:
		_check(Meta.unlocked(id) == (id == "knight"), "only the knight is open: " + id)
	save.data["essence"] = 0
	_check(not Altar.buy("hp") and not Meta.unlock("mage") and not Talents.buy_mastery("knight"), "nothing is free")
	save.data["essence"] = 100000
	var plain: Node = Hero.new()
	root.add_child(plain)
	plain.setup("knight")
	for id: String in Altar.NODES:
		while Altar.buy(id):
			pass
		_check(Altar.rank(id) == 5, "full: " + id)
	_check(save.data["essence"] == 100000 - 20250, "the altar costs 20 250: %d" % (100000 - save.data["essence"]))
	var strong: Node = Hero.new()
	root.add_child(strong)
	strong.setup("knight")
	_check(strong.max_hp == roundf(plain.max_hp * 1.6) and strong.armor == plain.armor, "of a pair one works: %s %s" % [strong.max_hp, strong.armor])
	_check(Altar.choose("armor") and Altar.total("armor") == 25.0 and Altar.total("hp") == 0.0, "the pair is switched for free")
	_check(Altar.total("damage") > 0 and Altar.total("wind") == 0.0 and Altar.total("guard") > 0, "other pairs keep their own choice")
	_check(Altar.choose("hp") and Altar.total("hp") > 0, "and switched back")
	_check(Talents.points("knight") == 0, "no points without mastery")
	var before: int = save.data["essence"]
	while Talents.buy_mastery("knight"):
		pass
	_check(before - save.data["essence"] == 4500 and Talents.points("knight") == 18 and Talents.points("mage") == 0, "mastery: 4 500 for 18 points of one hero")
	for branch: Array in Talents.tree("knight").values():
		for row: Dictionary in branch:
			_check(Talents.learn("knight", row["id"]), "learnt " + row["id"])
	_check(Talents.points("knight") == 0, "18 points buy the whole tree")
	before = save.data["essence"]
	save.data["cleared"] = -1
	_check(not Meta.unlock("mage") and not Meta.unlocked("mage") and save.data["essence"] == before, "no other hero before the first win")
	save.data["cleared"] = 0
	for id: String in Meta.HERO_PRICE:
		_check(Meta.unlock(id), "unlocked " + id)
	_check(before - save.data["essence"] == 25200, "heroes cost 25 200")
	print("meta: errors=%d" % _errors)
	quit(_errors)
	return true
