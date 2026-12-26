extends SceneTree
## The pass of the month: what it pays, how a new month starts and which list is believed.

var _frame := 0
var _errors := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false
	var save: Node = root.get_node("SaveGame")
	var store: Node = root.get_node("Store")
	var Meta: GDScript = load("res://game/meta.gd")
	var Season: GDScript = load("res://game/season.gd")
	var Skins: GDScript = load("res://game/skins.gd")
	DirAccess.remove_absolute(Season.CACHE)
	Season._table = {}
	for key: String in ["season", "looks_owned", "looks"]:
		save.data.erase(key)
	store.pro_month = ""
	store.spend(store.gems)

	_check(Season.table().has("2026-12"), "the list that comes with the game")
	_check(Season.of("2031-03").name != "" and Skins.LOOKS.has(Season.of("2031-03").look), "a month nobody wrote down")
	_check(Season.days_left() >= 1 and Season.days_left() <= 31, "days left")
	_check(not Season.take("not a list") and not Season.take('{"seasons": {"2030-01": {"name": "X", "hero": "nobody", "look": "skin3"}}}'), "bad lists are refused")
	_check(Season.take('{"seasons": {"2030-01": {"name": "A NAME FAR TOO LONG FOR ANY TITLE BAR", "hero": "mage", "look": "skin2"}}}'), "a newer list")
	_check(Season.of("2030-01").hero == "mage" and Season.of("2030-01").name.length() == Season.NAME_LENGTH and Season.table().has("2026-12"), "laid over the old one")

	Meta.season_xp(7200)
	_check(Meta.season_level() == 7, "seven levels")
	var essence: int = save.data["essence"]
	Meta.season_collect()
	_check(save.data["essence"] > essence and store.gems == 5, "the free road: %d" % store.gems)
	store.add(600)
	_check(Meta.buy_pro() and Meta.season_pro() and store.gems == 5, "pro for gems")
	Meta.season_collect()
	var prize: Dictionary = Season.of()
	_check(Skins.owns(prize.hero, prize.look), "the look of the month")
	var gems: int = store.gems
	Meta.season_collect()
	_check(store.gems == gems, "paid once")

	# A month ends with things still to collect.
	save.data["season"] = {"id": "2030-01", "xp": 3000}
	store.pro_month = "2030-01"
	gems = store.gems
	_check(Meta.season_level() == 0 and not Meta.season_pro(), "a new month starts over, pro included")
	_check(store.gems == gems + 2 + 5 + 8, "what was reached is handed over: %d" % (store.gems - gems))
	Skins.give_look("mage", "skin2")
	gems = store.gems
	Meta.give("look", "2030-01")
	_check(store.gems == gems + Meta.SPARE_LOOK_GEMS, "gems instead of a second look")
	DirAccess.remove_absolute(Season.CACHE)
	print("season: errors=%d" % _errors)
	quit(1 if _errors > 0 else 0)
	return true
