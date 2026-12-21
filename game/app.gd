extends Node
## Root of the game: shows menu screens and keeps the run alive underneath them.

const Screen := preload("res://ui/screen.gd")
const Game := preload("res://game/game.gd")

var screens: Dictionary
var run: Node
var stack: Array[String] = []
var _result: Dictionary = {}
var _revived := false
var _layer := CanvasLayer.new()
var _view: Control


func _ready() -> void:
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
	assert(screens.has(id), "Unknown screen: " + id)
	# One revive per run.
	if id == "ReviveOffer" and _revived:
		id = "RunStats"
	stack.append(id)
	_show()


func act(action: String) -> void:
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
		"@plugin_test":
			_layer.add_child(load("res://scenes/plugin_test.tscn").instantiate())
		_:
			open(action)


func back() -> void:
	if stack.size() > 1:
		stack.pop_back()
		_show()
	elif run:
		resume()


func open_menu() -> void:
	_end_run()
	stack = ["Main"]
	_show()


func start_run() -> void:
	_end_run()
	run = Game.new()
	run.hero_id = SaveGame.data["hero"]
	run.finished.connect(_on_finished)
	run.pause_requested.connect(pause)
	add_child(run)
	resume()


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
	values.merge({"wave": 0, "kills": 0, "run_coins": 0, "time": "00:00"})
	if not _result.is_empty():
		values.merge(_result, true)
	elif run:
		values.merge(run.stats(), true)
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
	elif stack.size() > 1:
		back()
