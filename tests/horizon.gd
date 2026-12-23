extends SceneTree
## Records are kept per hero, the week has its rules, colours are earned, and there is always a goal.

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
	var Records: GDScript = load("res://game/records.gd")
	var Weekly: GDScript = load("res://game/weekly.gd")
	var Skins: GDScript = load("res://game/skins.gd")
	var Goals: GDScript = load("res://game/goals.gd")
	if _frame == 3:
		# --- the week ---
		_check(Weekly.week("2026-12-21") == Weekly.week("2026-12-27"), "Monday and Sunday share a week")
		_check(Weekly.week("2026-12-28") == Weekly.week("2026-12-27") + 1, "Monday turns the week")
		_check(Weekly.days_left("2026-12-21") == 7 and Weekly.days_left("2026-12-27") == 1, "days left")
		var met := {}
		for number in range(2900, 3000):
			var rules: Array = Weekly.rules(number)
			_check(rules == Weekly.rules(number) and rules.size() == 3 and rules[1] != rules[2], "rules of week %d: %s" % [number, rules])
			_check(Weekly.BOONS.has(rules[0]) and Weekly.HARDSHIPS.has(rules[1]) and Weekly.HARDSHIPS.has(rules[2]), "one gift, two hardships")
			for id: String in rules:
				met[id] = true
		_check(met.size() == Weekly.BOONS.size() + Weekly.HARDSHIPS.size(), "every rule comes round")
		# --- records ---
		var run := {"hero": "mage", "best_combo": 12, "depth": 31, "seconds": 900, "won": false, "mode": ""}
		Records.add(run, 0)
		run.merge({"won": true, "best_combo": 5, "depth": 52, "seconds": 1500}, true)
		Records.add(run, 2)
		run.merge({"seconds": 1700}, true)
		Records.add(run, 1)
		run.merge({"seconds": 100, "mode": "rush"}, true)
		Records.add(run, 3)
		var row: Dictionary = Records.of("mage")
		_check(row == {"runs": 4, "combo": 12, "depth": 52, "wins": 3, "time": 1500, "level": 2}, "the best stays: %s" % row)
		_check(Records.of("knight").is_empty(), "each hero apart")
		# --- the pay of the week ---
		var number: int = Weekly.week()
		var won := {"run_id": "w1", "hero": "knight", "mode": "weekly", "week": number, "won": true, "seconds": 800, "xp": 0, "kills": 0, "depth": 52, "essence": 10, "bosses": 0}
		var before: int = save.data["essence"]
		var gems: int = _app._apply(won.duplicate(), 0)
		_check(gems == Weekly.GEMS and save.data["essence"] == before + 10 + Weekly.ESSENCE, "first win pays: %d %d" % [gems, save.data["essence"] - before])
		won.merge({"run_id": "w2", "seconds": 700}, true)
		before = save.data["essence"]
		gems = _app._apply(won.duplicate(), 0)
		_check(gems == 0 and save.data["essence"] == before + 10, "and only once")
		_check(Weekly.best_time(number) == 700, "the faster time stays")
		# --- colours ---
		save.data["stats"] = {}
		save.data.merge({"wins": 0, "best_floor": 0, "total_kills": 0, "runs": 0}, true)
		save.data["skins"] = {}
		Skins.wear("knight", "gilded")
		_check(Skins.worn("knight") == "" and Skins.count() == 0, "nothing earned, nothing to wear")
		save.data["wins"] = 1
		Skins.wear("knight", "gilded")
		_check(Skins.worn("knight") == "gilded" and Skins.worn("mage") == "", "the earned dye goes on one hero")
		Skins.wear("knight", "")
		_check(Skins.worn("knight") == "", "and comes off")
		# --- a goal for every stage of the game ---
		save.data.merge({"runs": 0, "essence": 0, "altar": {}, "weekly_won": 0, "wins": 0, "cleared": -1}, true)
		_check(Goals.next().begins_with("Step into"), "the first goal: " + Goals.next())
		save.data.merge({"runs": 3, "essence": 500}, true)
		_check(Goals.next().contains("Altar"), "then the altar")
		save.data["essence"] = 0
		_check(Goals.next().begins_with("Week's"), "then the week: " + Goals.next())
		save.data["weekly_won"] = number
		_check(Goals.next().contains("colours"), "then colours: " + Goals.next())
		for id: String in Skins.ALL:
			var goal: Dictionary = load("res://game/meta.gd").achievements[Skins.ALL[id][2]]
			if goal["stat"] in ["wins", "runs", "best_floor"]:
				save.data[goal["stat"]] = 100
			elif goal["stat"] == "kills":
				save.data["total_kills"] = 100000
			else:
				save.data["stats"][goal["stat"]] = 100
		_check(Skins.closest() == "" and Goals.next().begins_with("Win on difficulty"), "then the climb: " + Goals.next())
		save.data["cleared"] = 10
		_check(Goals.next() != "", "and never nothing")
		# --- a weekly run walks the same dungeon twice ---
		save.data["mode"] = "weekly"
		_app.act("@run")
	if _frame == 10:
		var run: Node = _app.run
		_check(run.mode == "weekly" and run.week == Weekly.week() and run.difficulty == 0, "the weekly run starts")
		for id: String in ["glass", "titans", "swarm"]:
			_check(run.rule(id) == (id in Weekly.rules(run.week)), "rule %s follows the week" % id)
		set_meta(&"shape", run.cells.keys())
		_app.act("@run")
	if _frame == 20:
		_check(_app.run.cells.keys() == get_meta(&"shape"), "the same rooms")
		print("horizon: errors=%d" % _errors)
		quit(1 if _errors else 0)
		return true
	return false
