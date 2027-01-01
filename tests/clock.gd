extends SceneTree
## The time of the network: what it opens, what stays closed without it, and that the phone's clock has no say.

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
	var Clock: GDScript = load("res://game/clock.gd")
	var Meta: GDScript = load("res://game/meta.gd")
	var Weekly: GDScript = load("res://game/weekly.gd")
	_check(Clock.read(" Fri, 01 Jan 2027 20:01:02 GMT") == 1798761600 + 20 * 3600 + 62, "the date of a server")
	for bad: String in ["", "yesterday", "Fri, 01 Foo 2027 20:01:02 GMT", "Fri, 01 Jan 2027 20:01 GMT"]:
		_check(Clock.read(bad) == 0, "not a date: " + bad)
	_check(not Clock.believe(1000), "a server with a dead clock")

	save.data.erase("season")
	save.data.erase("season_later")
	save.data.erase("login")
	save.data.erase("daily")
	save.data["mode"] = ""
	Clock.forget()
	_check(not Clock.known() and Meta.day() == "" and Weekly.week() == 0, "nothing is known")
	_check(not Meta.login_ready() and not Meta.buy_deal() and not Meta.buy_pro(), "nothing of the day is given")
	Meta.count("kills", 500)
	for id: String in Meta.todays_quests():
		_check(not Meta.quest_claimable(id), "no quest is done")
	Meta.season_xp(1200)
	_check(Meta.season_level() == 0, "the pass stands still")
	for id: String in app.TIMED:
		app.open(id)
		_check(app.current() == "ConnectionLost" and app.wanted == id, id + " is closed")
		app.stack.pop_back()
	for mode: String in app.TIMED_MODES:
		save.data["mode"] = mode
		app.open("Loadout")
		app.start_run()
		_check(app.run == null and app.current() == "ConnectionLost", mode + " does not begin")
		app.stack.pop_back()
	save.data["mode"] = ""

	# The answer comes while the closed door is on the screen.
	app.open("SeasonPass")
	_check(Clock.believe(1798761600 + 3600), "the time is told")
	app._on_time(true)
	_check(app.current() == "SeasonPass" and not app.stack.has("ConnectionLost"), "what was wanted opens")
	_check(Meta.day() == "2027-01-01" and Meta.season()["id"] == "2027-01", "the day and the month")
	_check(Meta.season_level() == 1 and not save.data.has("season_later"), "what was earned without a network counts once")
	_check(int(Meta.today_stats().get("kills", 0)) == 0, "the kills of no day")
	_check(Meta.login_ready(), "the login of the day")
	Meta.claim_login()
	_check(not Meta.login_ready(), "once a day")
	Clock.believe(1798761600 + 86400 + 60)
	_check(Meta.login_ready() and Clock.seconds_to_midnight() > 86000, "the next day")
	# Lost again: what is already there is not thrown away.
	Meta.count("kills", 7)
	Clock.forget()
	_check(int(Meta.daily()["stats"].get("kills", 0)) == 7 and Meta.season_level() == 1, "the day is kept while nobody knows the time")
	print("clock: errors=%d" % _errors)
	quit(mini(_errors, 1))
