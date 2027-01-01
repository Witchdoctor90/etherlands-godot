extends SceneTree
## The trainer takes the hero anywhere at any moment, in the middle of a scene too. Nothing of the
## place before may go on in the next one.

var app: Node
var panel: Node
var errors := 0


func _initialize() -> void:
	seed(4)
	_go()


func check(what: String, right: bool) -> void:
	if not right:
		errors += 1
		print("WRONG: ", what)


func wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await physics_frame


func find(text: String, under: Node) -> Button:
	for child in under.get_children():
		if child is Button and child.text.begins_with(text):
			return child
		var inside := find(text, child)
		if inside:
			return inside
	return null


func press(tab: String, text: String) -> void:
	panel.open()
	panel._switch(tab)
	var button := find(text, panel._body)
	check("button " + text, button != null)
	if button:
		button.pressed.emit()


## Presses it, closes the panel and looks at the room the hero is in now.
func travel(text: String, type: String) -> void:
	press("Run", text)
	check(text + ": the run goes on by itself", panel.is_open() or app.run.process_mode == Node.PROCESS_MODE_INHERIT)
	panel.close()
	await wait(0.6)
	var run: Node = app.run
	check(text + ": in " + type, run.cells[run.at]["type"] == type)
	check(text + ": nothing is won yet", type == "start" or not run.cells[run.at]["cleared"])
	check(text + ": its boss is there", not type in ["boss", "heart"] or is_instance_valid(run._boss) and run._boss.is_inside_tree())
	check(text + ": the hall only there", (run.finale != null) == (type == "heart"))
	check(text + ": one hall at most", run.get_children().filter(func(child: Node) -> bool: return child.name.begins_with("Finale") or child.get_script() == load("res://game/finale.gd")).size() == int(type == "heart"))
	check(text + ": the map", run._map.visible == (type != "heart"))
	check(text + ": no last words of another", run._farewell == null and run._camera.get_parent() == run._hero)


func _go() -> void:
	app = load("res://scenes/app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	panel = app.trainer
	panel.god = true
	app.start_run()
	await wait(0.3)
	await travel("To him, with", "heart")
	app.run.finale._world.done = true
	await wait(2.0)
	await travel("To him, with", "heart")
	await travel("2-2", "start")
	await travel("boss", "boss")
	for goal: Array in [["To him, with", "heart"], ["fight", "fight"], ["boss", "boss"]]:
		await travel("2-2", "start")
		await travel("boss", "boss")
		await wait(2.0)
		press("Foes", "Kill all")
		panel.close()
		await wait(1.0)
		check("its last words", app.run._farewell != null)
		if goal[1] != "heart":
			press("Run", "3-2")
		await travel(goal[0], goal[1])
	# A door that is closing leads nowhere any more.
	await travel("1-1", "start")
	app.run._leave(app.run._enter.bind(Vector2i(99, 99), Vector2i.UP), "fx-tr-iris")
	await travel("To him, with", "heart")
	await wait(1.0)
	check("the screen is open again", not app.run.screen_fx._closing)
	app.run.finale._world.done = true
	await wait(8.0)
	press("Foes", "Kill all")
	panel.close()
	await wait(0.3)
	check("he is beaten, not gone", is_instance_valid(app.run.finale.guard))
	print("teleport errors=", errors)
	quit(mini(errors, 1))
