extends Node
## Root of the game: shows menu screens and keeps the run alive underneath them.

const Screen := preload("res://ui/screen.gd")
const Game := preload("res://game/game.gd")
const Services := preload("res://game/services.gd")
const Talents := preload("res://game/talents.gd")

var screens: Dictionary
var run: Node
var services := Services.new()
var stack: Array[String] = []
var _result: Dictionary = {}
var _revived := false
var _layer := CanvasLayer.new()
var _view: Control


func _ready() -> void:
	# The pack's pointers on computers; phones have no cursor.
	Input.set_custom_mouse_cursor(SpriteLibrary.frame("cr-cur-arrow"))
	Input.set_custom_mouse_cursor(SpriteLibrary.frame("cr-cur-hand"), Input.CURSOR_POINTING_HAND)
	screens = JSON.parse_string(FileAccess.get_file_as_string("res://ui/screens.json"))
	_layer.layer = 10
	add_child(_layer)
	get_tree().set_quit_on_go_back(false)
	Ads.rewarded.connect(_on_rewarded)
	Store.gems_changed.connect(func(_total: int) -> void: _show())
	open_menu()


func current() -> String:
	return stack.back() if not stack.is_empty() else ""


func open(id: String) -> void:
	if SCREEN_SOUNDS.has(id):
		Sound.play(SCREEN_SOUNDS[id])
	assert(screens.has(id), "Unknown screen: " + id)
	# One revive per run.
	if id == "ReviveOffer" and _revived:
		id = "RunStats"
	stack.append(id)
	_show()


func act(action: String) -> void:
	Sound.play("click")
	var command := action.get_slice(":", 0)
	var argument := action.get_slice(":", 1) if ":" in action else ""
	match command:
		"@run":
			start_run()
		"@menu":
			open_menu()
		"@resume":
			resume()
		"@back":
			back()
		"@tab":
			stack[-1] = argument
			_show()
		"@hero":
			SaveGame.data["hero"] = argument
			SaveGame.save()
			stack.pop_back()
			open("HeroDetail")
		"@buy":
			Store.buy(argument)
		"@revive":
			if run and Store.spend(20):
				_revive()
		"@revive_ad":
			Ads.show_rewarded()
		"@do":
			if run:
				_do(argument, action.get_slice(":", 2))
			else:
				open_menu()
		"@talent":
			Talents.learn(SaveGame.data["hero"], argument)
			_show()
		"@weapon":
			# Debug builds: walks through every weapon of the table.
			resume()
			var list: Array = Data.weapons.keys()
			run.hero().equip(list[(list.find(run.hero().weapon["id"]) + 1) % list.size()])
		"@sound":
			Sound.toggle()
			_show()
		"@skip":
			resume()
			run.skip_stage()
		"@plugin_test":
			_layer.add_child(load("res://scenes/plugin_test.tscn").instantiate())
		_:
			open(action)


func back() -> void:
	if stack.size() > 1:
		stack.pop_back()
		_show()
	# The system back button leaves a room screen, never a finished run.
	elif run and _result.is_empty():
		resume()


func open_menu() -> void:
	_end_run()
	Sound.music("chillstep_140bpm_loop")
	stack = ["Main"]
	_show()


func start_run() -> void:
	_end_run()
	run = Game.new()
	run.hero_id = SaveGame.data["hero"]
	run.finished.connect(_on_finished)
	run.pause_requested.connect(pause)
	run.interact.connect(_on_interact)
	services.run = run
	add_child(run)
	resume()


## Screens that have a sound of their own when they open.
const SCREEN_SOUNDS := {"LevelUp": "levelup", "Achievements": "achievement", "DailyQuests": "quest", "RunChest": "chest", "Pause": "menu"}


func _on_interact(id: String) -> void:
	run.set_active(false)
	stack.clear()
	open(id)


func _do(command: String, argument: String) -> void:
	var next: String = services.act(command, argument)
	if next.is_empty():
		resume()
	elif next in ["MerchantBought", "SmithDone"]:
		stack.clear()
		open(next)
	else:
		open(next)


func pause() -> void:
	run.set_active(false)
	stack.clear()
	open("Pause")


func resume() -> void:
	# Room screens can be opened from the dev list without a run.
	if not run:
		open_menu()
		return
	stack.clear()
	if _view:
		_view.queue_free()
		_view = null
	run.set_active(true)


func _on_finished(won: bool) -> void:
	Sound.music("chillstep_140bpm_loop" if not won else "elven_chant_76bpm_loop")
	_result = run.stats()
	_result["won"] = won
	run.set_active(false)
	stack.clear()
	open("RunVictory" if won else "RunDefeat")


func _on_rewarded() -> void:
	if current() == "ReviveOffer":
		_revive()


func _revive() -> void:
	if not run:
		return
	_revived = true
	_result = {}
	run.revive()
	resume()


func _end_run() -> void:
	if run:
		run.queue_free()
		run = null
	_result = {}
	_revived = false


func _values() -> Dictionary:
	var values: Dictionary = SaveGame.data.duplicate()
	values["hero"] = String(values["hero"]).capitalize()
	values["gems"] = Store.gems
	values["level"] = SaveGame.level_for(values["xp"])
	var best: int = values["best_floor"]
	values["best"] = "%d-%d" % [best / 10, best % 10] if best > 0 else "-"
	values.merge({"floor": "1-1", "kills": 0, "run_coins": 0, "time": "00:00", "kept": 0}, false)
	if not _result.is_empty():
		values.merge(_result, true)
	elif run:
		values.merge(run.stats(), true)
	if not _result.is_empty():
		values["kept"] = _result["run_coins"] if _result["won"] else _result["run_coins"] / 2
	return values


func _show() -> void:
	if stack.is_empty():
		return
	# The run counts once, when its statistics appear.
	if current() == "RunStats" and _result.has("won") and not _result.has("saved"):
		SaveGame.finish_run(_result, _result["won"])
		_result["saved"] = true
	if _view:
		_view.queue_free()
	var data: Dictionary = screens[current()]
	var about_hero := Talents.screen(current(), SaveGame.data["hero"])
	if not about_hero.is_empty():
		data = about_hero
	if run:
		var live: Dictionary = services.screen(current())
		if not live.is_empty():
			data = live
	if current() == "Pause" and OS.is_debug_build():
		data = data.duplicate(true)
		data["buttons"].append(["Next stage (dev)", "@skip"])
		if run:
			data["buttons"].append(["Next weapon (dev): %s" % run.hero().weapon["name"], "@weapon"])
	if current() == "Main" and OS.is_debug_build():
		data = data.duplicate(true)
		data["buttons"].append(["All screens (dev)", "DevIndex"])
		data["buttons"].append(["Plugin test (dev)", "@plugin_test"])
	if current() == "DevIndex":
		data = {"title": "All screens", "lines": [], "sprite": "", "popup": false, "buttons": [["Back", "@back"]]}
		for id: String in screens:
			if id != "DevIndex":
				data["buttons"].append([id, id])
	_view = Screen.new()
	_view.setup(data, _values())
	_view.chosen.connect(act)
	_layer.add_child(_view)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	# A phone call or a switch to another app pauses the run.
	elif what == NOTIFICATION_APPLICATION_PAUSED and run and stack.is_empty():
		pause()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()


func _go_back() -> void:
	if stack.is_empty():
		if run:
			pause()
	elif stack.size() == 1 and current() == "Main":
		get_tree().quit()
	elif current() == "Pause":
		resume()
	else:
		back()
