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
			for animation in ["idle", "run", "dodge", "death", "ability", "attack", "shoot", "hit", "revive"]:
				_check(Sprites.has("hero-%s-%s-skin-%s" % [hero, animation, id]), "%s %s %s" % [hero, animation, id])
				if Skins.rank(id) != "epic":
					_check(Sprites.has("hero-%s-%s-skin-%s-light" % [hero, animation, id]), "glow %s %s %s" % [hero, animation, id])
				if Skins.rank(id) == "mythic":
					_check(Sprites.has("hero-%s-%s-skin-%s-form2" % [hero, animation, id]), "second form %s %s %s" % [hero, animation, id])
			for animation: String in ["side-idle", "side-run", "side-hit", "jump", "air", "land", "ledge", "fall", "fall-in", "fall-out", "fall-hit", "fall-lean", "fall-lean-in"]:
				_check(Sprites.has("hero-%s-%s-skin-%s" % [hero, animation, id]), "from the side %s %s %s" % [hero, animation, id])
			for picture: String in ["smash", "drop"]:
				_check(Sprites.has("scene-dim-%s-hero-%s-skin-%s" % [picture, hero, id]), "picture %s %s %s" % [picture, hero, id])
			_check(Sprites.has("por-%s-skin-%s" % [hero, id]), "portrait %s %s" % [hero, id])
			_check(Skins.TALES.has(id) and Skins.OUTFIT_NAMES.has(id), "words of " + id)
			for kind: String in ["trail", "flash"] + {"knight": ["bash", "rampart"], "mage": ["wave", "well"], "archer": ["rain", "volley"], "rogue": ["shadowstep", "smoke"], "priest": ["holywave", "sanctuary"], "engineer": ["tesla", "turret-appear", "turret-idle", "turret-shoot", "turret-idle-light"]}[hero] + (["revive"] if Skins.rank(id) != "epic" else []):
				_check(Sprites.has("fx-%s-skin-%s-%s" % [hero, id, kind]), "effect %s %s %s" % [hero, id, kind])
			_check(not Skins.CHARMS.has(id) or Sprites.has(Skins.CHARMS[id]), "charm of " + id)
	var had: int = store.gems
	store.gems = 0
	_check(not Skins.dress("mage", "star") and not Skins.owned("star"), "nothing without gems")
	store.gems = Skins.price("star")
	_check(Skins.dress("mage", "star") and store.gems == 0, "the price is taken")
	_check(Skins.strip("mage", "idle") == "hero-mage-idle-skin-star", "worn")
	_check(Skins.dress("mage", "star") and Skins.strip("mage", "idle") == "hero-mage-idle", "taken off")
	_check(Skins.dress("mage", "star") and store.gems == 0, "worn again for free")
	_check(not Skins.dress("knight", "star"), "only its own hero")
	store.gems = 1500
	_check(Skins.price("star") == 400 and Skins.price("wall") == 900 and Skins.price("wyrm") == 1500, "a price for each rank")
	_check(not Skins.dress("archer", "rain") and store.gems == 1500, "the outfit of a pass is not sold")
	_check(Skins.dress("knight", "wyrm") and store.gems == 0, "a mythic one")
	_check(Skins.turning("knight") != "" and Skins.turning("mage") == "", "only it turns")
	_check(Skins.strip("knight", "idle") == "hero-knight-idle-skin-wyrm", "first form")
	Skins.second = true
	_check(Skins.strip("knight", "idle") == "hero-knight-idle-skin-wyrm-form2" and Skins.face("knight") == "por-knight-skin-wyrm-form2", "second form")
	_check(Skins.strip("mage", "idle") == "hero-mage-idle-skin-star", "the others have one form")
	_check(Skins.strip("knight", "side-idle") == "hero-knight-side-idle-skin-wyrm-form2", "seen from the side")
	_check(Skins.strip("mage", "side-idle") == "hero-mage-side-idle-skin-star", "the mage seen from the side")
	_check(Skins.strip("mage", "nothing") == "hero-mage-nothing", "own clothes where no strip is drawn")
	_check(Skins.scene("scene-dim-smash", "knight").ends_with("-skin-wyrm-form2") and Skins.scene("scene-dim-drop", "mage").ends_with("-skin-star"), "the pictures over the screen")
	_check(Skins.scene("scene-none", "mage") == "scene-none-hero-mage", "the plain hero where no picture is drawn")
	Skins.second = false
	Skins.put_on("knight", "")
	_check(Skins.strip("knight", "idle") == "hero-knight-idle" and Skins.owned("wyrm"), "own clothes again")
	store.gems = had
	store._write()
	save.data.erase("outfits")
	save.data.erase("outfit")
	save.save()
	print("outfits: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true
