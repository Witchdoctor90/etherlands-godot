extends SceneTree
## Legendary skins: bought once with gems, worn by their own hero, every sprite present.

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
	if _frame < 3:
		return false
	var save: Node = root.get_node("SaveGame")
	var data: Node = root.get_node("Data")
	var store: Node = root.get_node("Store")
	var Skins: GDScript = load("res://game/skins.gd")
	var Sprites: GDScript = load("res://scripts/sprite_library.gd")
	save.data.erase("outfits")
	save.data.erase("outfit")
	for hero: String in data.heroes:
		for id: String in Skins.OUTFITS[hero]:
			for animation in ["idle", "run", "dodge", "death"]:
				_check(Sprites.has("hero-%s-%s-skin-%s" % [hero, animation, id]), "%s %s %s" % [hero, animation, id])
			_check(Sprites.has("por-%s-skin-%s" % [hero, id]), "portrait %s %s" % [hero, id])
	var had: int = store.gems
	store.gems = 0
	_check(not Skins.dress("mage", "star") and not Skins.owned("star"), "nothing without gems")
	store.gems = Skins.PRICE
	_check(Skins.dress("mage", "star") and store.gems == 0, "the price is taken")
	_check(Skins.strip("mage", "idle") == "hero-mage-idle-skin-star", "worn")
	_check(Skins.dress("mage", "star") and Skins.strip("mage", "idle") == "hero-mage-idle", "taken off")
	_check(Skins.dress("mage", "star") and store.gems == 0, "worn again for free")
	_check(not Skins.dress("knight", "star"), "only its own hero")
	store.gems = had
	store._write()
	save.data.erase("outfits")
	save.data.erase("outfit")
	save.save()
	print("outfits: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true
