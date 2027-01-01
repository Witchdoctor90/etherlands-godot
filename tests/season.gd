extends SceneTree
## The pass of a season: what it pays, how a new one starts and which list is believed.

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
	DirAccess.remove_absolute(Season.CACHE)
	Season._table = {}
	save.data.erase("season")
	store.pro_month = ""
	store.spend(store.gems)

	_check(Season.table().has("2027-01"), "the list that comes with the game")
	_check(Season.of("2031-03").name != "", "a season nobody wrote down")
	_check(Season.days_left() >= 1 and Season.days_left() <= 62, "days left")
	_check(not Season.take("not a list") and not Season.take('{"seasons": {"2030-01": {"title": "X"}}}'), "bad lists are refused")
	_check(Season.take('{"seasons": {"2030-01": {"name": "A NAME FAR TOO LONG FOR ANY TITLE BAR", "outfit": "nobody"}}}'), "a newer list")
	_check(Season.of("2030-01").name.length() == Season.NAME_LENGTH and Season.table().has("2027-01"), "laid over the old one")
	var Clock: GDScript = load("res://game/clock.gd")
	for row: Array in [[1798761600 + 5 * 86400, "2027-01", 54], [1798761600 + 58 * 86400, "2027-01", 1], [1798761600 + 59 * 86400, "2027-03", 61], [1798761600 + 364 * 86400, "2027-11", 1]]:
		Clock.believe(row[0])
		_check(Season.month() == row[1] and Season.days_left() == row[2], "two months: %s %d" % [Season.month(), Season.days_left()])
	Clock.believe(1798761600 + 86400)
	save.data.erase("season")
	save.data["outfits"] = []

	var sum := func(rows: Array, kind: String) -> int:
		return rows.filter(func(row: Array) -> bool: return row[0] == kind).reduce(func(all: int, row: Array) -> int: return all + int(row[1]), 0)
	_check(Meta.SEASON_FREE.size() == 25 and Meta.SEASON_PRO.size() == 25, "twenty-five levels")
	_check(sum.call(Meta.SEASON_PRO, "essence") == 0, "no strength for money")
	Meta.season_xp(25300)
	_check(Meta.season_level() == 25, "the top")
	var essence: int = save.data["essence"]
	Meta.season_collect()
	_check(save.data["essence"] >= essence + sum.call(Meta.SEASON_FREE, "essence") and store.gems == sum.call(Meta.SEASON_FREE, "gems"), "the free road: %d" % store.gems)
	store.add(Meta.PRO_PRICE)
	var gems: int = store.gems
	_check(Meta.buy_pro() and Meta.season_pro() and store.gems == gems - Meta.PRO_PRICE, "pro for gems")
	gems = store.gems
	Meta.season_collect()
	_check(store.gems == gems + sum.call(Meta.SEASON_PRO, "gems") and save.data["outfits"] == ["frost"], "the paid road ends with the outfit")
	gems = store.gems
	Meta.season_collect()
	_check(store.gems == gems, "paid once")
	var Skins: GDScript = load("res://game/skins.gd")
	_check(not Skins.sold("frost") and Skins.sold("sun"), "the outfit of a pass is not sold")

	# A season ends with things still to collect; it had no outfit that anyone could wear.
	save.data["season"] = {"id": "2030-01", "xp": 25000}
	store.pro_month = "2030-01"
	gems = store.gems
	_check(Meta.season_level() == 0 and not Meta.season_pro(), "a new season starts over, pro included")
	_check(store.gems == gems + sum.call(Meta.SEASON_FREE, "gems") + sum.call(Meta.SEASON_PRO, "gems") + Meta.INSTEAD_OF_OUTFIT, "what was reached is handed over: %d" % (store.gems - gems))
	DirAccess.remove_absolute(Season.CACHE)
	print("season: errors=%d" % _errors)
	quit(1 if _errors > 0 else 0)
	return true
