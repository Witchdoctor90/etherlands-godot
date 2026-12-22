extends SceneTree
## Presses every button of the trainer, in a run and outside one. Errors show as
## SCRIPT ERROR lines; the file keeps no progress of its own.

var frame := 0
var app: Node
var trainer: Node
var errors := 0
var pressed := 0
var tab := 0
var queue: Array = []
## These leave the run or the trainer itself; they are pressed last or not at all.
const SKIP := ["CLOSE", "Win now", "Lose now", "Kill the hero", "Reset all progress", "All screens", "Quality 0"]


func _initialize() -> void:
	app = load("res://scenes/app.tscn").instantiate()
	root.add_child(app)


func check(what: String, ok: bool) -> void:
	if not ok:
		errors += 1
		print("FAIL: ", what)


func buttons(node: Node, found: Array) -> Array:
	if node is Button:
		found.append(node)
	for child in node.get_children():
		buttons(child, found)
	return found


func labels() -> Array:
	return buttons(trainer._body, []).map(func(b: Button) -> String: return b.text if b.text != "" else b.name)


func press(text: String) -> bool:
	for button: Button in buttons(trainer._body, []):
		if button.text.trim_prefix("[x] ").trim_prefix("[ ] ") == text:
			button.pressed.emit()
			return true
	return false


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		trainer = app.trainer
		check("trainer is there in the editor build", trainer != null)
		app.act("@run")
	if frame == 20:
		trainer.open()
		check("opens", trainer.is_open() and app.run.process_mode == Node.PROCESS_MODE_DISABLED)
		for name: String in trainer.TABS:
			trainer._switch(name)
			queue.append([name, buttons(trainer._body, []).size()])
		print(queue)
		queue = trainer.TABS.duplicate()
	# One tab a few frames: every button of it, found again after each rebuild.
	if frame > 25 and frame % 5 == 0 and not queue.is_empty():
		var name: String = queue.pop_front()
		if not trainer.is_open():
			trainer.open()
		trainer._switch(name)
		var count := buttons(trainer._body, []).size()
		for i in count:
			if not app.run:
				app.act("@run")
			if not trainer.is_open():
				trainer.open()
				trainer._switch(name)
			var list := buttons(trainer._body, [])
			if i >= list.size():
				break
			var button: Button = list[i]
			if button.text.trim_prefix("[x] ").trim_prefix("[ ] ") in SKIP or button.text.begins_with("TAP"):
				continue
			button.pressed.emit()
			pressed += 1
		Engine.time_scale = 1.0
		print(name, ": ", count, " buttons")
	if frame == 80:
		# The cheats that hold: they reach the hero and the foes.
		app.start_run()
		trainer.open()
		trainer._switch("Hero")
		trainer.god = true
		trainer.damage_times = 10.0
	if frame == 84:
		var hero: Node = app.run.hero()
		var hp: float = hero.hp
		hero.hurt(1000.0)
		check("god mode", hero.hp == hp)
		check("damage x10", hero.strength() >= 9.9)
		trainer.foe_health = 5.0
	if frame == 88:
		trainer._switch("Foes")
		trainer._kill_all()
		trainer.spawn_count = 3
		trainer._spawn("slime")
		check("three spawned", app.run.enemies().size() == 3)
		check("their health", app.run.enemies()[0].hp > 100.0)
		trainer._spawn_boss("mini-cave")
		check("boss spawned", is_instance_valid(app.run._boss))
		trainer._kill_all()
		check("all dead", app.run.enemies().is_empty())
		trainer._switch("Run")
		trainer._jump(3, 2)
		check("jumped", app.run.floor_number == 3 and app.run.stage == 2)
		trainer.close()
		check("closes", not trainer.is_open() and app.run.process_mode == Node.PROCESS_MODE_INHERIT)
		trainer.god = false
	if frame == 100:
		trainer.open()
		trainer._switch("Run")
		check("win button", press("Win now"))
		check("trainer steps aside", not trainer.is_open())
	if frame == 110:
		app.open_menu()
		trainer.open()
		trainer._switch("Account")
		check("reset arms first", press("Reset all progress") and labels().has("TAP AGAIN: Reset all progress"))
		check("reset", press("TAP AGAIN: Reset all progress"))
		check("essence gone", root.get_node("SaveGame").data["essence"] == 0)
	if frame == 115:
		print("trainer: pressed=", pressed, " errors=", errors)
		quit(1 if errors else 0)
	return false
