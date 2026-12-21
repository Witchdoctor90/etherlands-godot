extends SceneTree
## godot --headless --fixed-fps 60 -s tests/play.gd : walks the menus and plays a run with a bot.

var _app: Node
var _frame := 0
var _errors := 0
var _shots := {10: "menu", 260: "run", 303: "pause"}


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_check_links()
	if _frame == 20:
		_app.act("@run")
	if _app.run and _app.stack.is_empty():
		_app.run._hero.hp = _app.run._hero.max_hp
		_app.run._controls.direction = Vector2.from_angle(_frame / 40.0)
	if _frame == 300:
		_app.run.pause_requested.emit()
		_check(_app.current() == "Pause", "pause screen")
	if _frame == 310:
		_app.act("@resume")
		_check(_app.stack.is_empty(), "resume")
	if _shots.has(_frame) and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/shot_%s.png" % _shots[_frame])
	if _app.current() == "RunVictory":
		for step in ["RunStats", "RunRewards", "RunChest", "RunLoot", "NewRecord", "@menu"]:
			_app.act(step)
		_check(_app.current() == "Main" and _app.run == null, "back to menu")
		return _finish("victory")
	return _finish("timeout") if _frame > 7200 else false


## Every button leads somewhere that exists, and every screen is reachable from the menu.
func _check_links() -> void:
	var seen := {"Main": true, "DevIndex": true}
	var queue := ["Main", "Pause", "RunVictory", "RunDefeat", "Loading", "LevelUp", "DailyDeal", "RateGame"]
	for id: String in queue:
		seen[id] = true
	while not queue.is_empty():
		var id: String = queue.pop_back()
		_app.stack.assign(["Main", id])
		_app._show()
		for entry: Array in _app.screens[id]["buttons"]:
			var target: String = entry[1]
			if target.begins_with("@tab:"):
				target = target.get_slice(":", 1)
			elif target.begins_with("@hero:"):
				target = "HeroDetail"
			elif target.begins_with("@"):
				continue
			_check(_app.screens.has(target), "%s: missing %s" % [id, target])
			if _app.screens.has(target) and not seen.has(target):
				seen[target] = true
				queue.append(target)
	for id: String in _app.screens:
		_check(seen.has(id), "unreachable: " + id)
	_app.open_menu()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr("FAIL ", message)


func _finish(how: String) -> bool:
	print("%s: screens=%d frames=%d errors=%d" % [how, _app.screens.size(), _frame, _errors])
	quit(1 if _errors or how != "victory" else 0)
	return true
