extends SceneTree
## Saves survive what phones do: old files, kills in the middle and news heard twice.

var _frame := 0
var _errors := 0
var _app: Node
var _before: Dictionary


func _initialize() -> void:
	_start()


func _start() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


## The app dies without a word and is opened again.
func _restart() -> void:
	_app.free()
	root.get_node("SaveGame").load_all()
	root.get_node("Store").load_account()
	_start()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _wipe() -> void:
	for name: String in ["save.json", "wallet.cfg", "progress.json", "settings.json", "account.json", "run.bin"]:
		if FileAccess.file_exists("user://" + name):
			DirAccess.remove_absolute("user://" + name)


func _process(_delta: float) -> bool:
	_frame += 1
	var save: Node = root.get_node("SaveGame")
	var store: Node = root.get_node("Store")
	match _frame:
		3:
			# Files of an earlier build are taken over.
			_wipe()
			var old := FileAccess.open("user://save.json", FileAccess.WRITE)
			old.store_string('{"coins": 777, "xp": 300, "runs": 7, "settings": {"master": 0.3}}')
			old.close()
			var wallet := ConfigFile.new()
			wallet.set_value("wallet", "gems", 42)
			wallet.save("user://wallet.cfg")
			save.data.erase("settings")
			save.load_all()
			store.load_account()
			_check(save.data["essence"] == 0 and save.data["xp"] == 0 and save.data["runs"] == 7 and not save.data.has("coins"),
				"power starts anew, records stay")
			_check(store.gems == 42, "old gems taken over")
			_check(FileAccess.file_exists("user://progress.json"), "progress file written")
			var progress: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://progress.json"))
			var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
			_check(not progress.has("settings") and is_equal_approx(settings["master"], 0.3), "settings lie apart")
			# A purchase Play tells about twice is paid once, also after a restart.
			_check(store.grant("token-1", 80) and store.grant("token-1", 80), "grant answers true")
			store.load_account()
			store.grant("token-1", 80)
			_check(store.gems == 122, "one purchase, one payment: %d" % store.gems)
		6:
			_app.act("@run")
		20:
			var run: Node = _app.run
			run.coins = 55.0
			run.essence = 30
			run.xp = 90
			run.hero().hp = 31.0
			run.hero().give("gun-shotgun")
			run.hero().wear(root.get_node("Data").items.keys().filter(func(id: String) -> bool: return root.get_node("Data").items[id]["kind"] == "equip")[0])
			run.loot.drop_weapon("gun-crossbow", run.hero().position + Vector2(20, 0))
			run.checkpoint()
			_before = run.snapshot()
			_restart()
		30:
			_app.act("@lobby")
		40:
			_app.act("@continue")
		50:
			var run: Node = _app.run
			_check(run != null, "the run goes on")
			var now: Dictionary = run.snapshot()
			for key: String in ["run_id", "floor_number", "stage", "coins", "essence", "xp", "seed", "biome", "at", "damage_bonus"]:
				_check(now[key] == _before[key], "%s: %s -> %s" % [key, _before[key], now[key]])
			for key: String in ["hp", "max_hp", "energy", "weapons", "items", "slot", "armor", "speed"]:
				_check(now["hero"][key] == _before["hero"][key], "hero %s: %s -> %s" % [key, _before["hero"][key], now["hero"][key]])
			_check(now["cells"].keys() == _before["cells"].keys(), "the same rooms")
			_check(run.loot.arms.size() == _before["cells"][_before["at"]]["arms"].size(), "the gun is still on the floor")
			# Killed again, then given up: counted once.
			_restart()
		60:
			var essence: int = save.data["essence"]
			var runs: int = save.data["runs"]
			var saved: Dictionary = load("res://game/run_save.gd").read()
			_app.abandon_saved()
			_check(save.data["essence"] == essence + 30 and save.data["runs"] == runs + 1, "given up: the essence is kept")
			# The same file back, as if the app died before it was removed.
			load("res://game/run_save.gd").write(saved)
			_app.abandon_saved()
			_check(save.data["essence"] == essence + 30 and save.data["runs"] == runs + 1, "never counted twice")
			_app.act("@run")
		70:
			_app.run.essence = 40
			_app.run.hero().hp = 1.0
			_app.run.hero().set("_hurt_left", 0.0)
			_app.run.hero().set("_shield_left", 0.0)
			_app.run.hero().set("_block_wait", 1.0)
			_app.run.second_life = false
			_app.run.hero().hurt(100000)
			_check(not _app.run.hero().is_alive(), "the hero is dead")
			# Closed during the death animation.
			_before = {"essence": save.data["essence"], "runs": save.data["runs"]}
			_restart()
		80:
			_check(save.data["runs"] == _before["runs"] + 1, "a death is counted after a restart")
			_check(save.data["essence"] == _before["essence"] + 40, "with its essence: %d" % (save.data["essence"] - _before["essence"]))
			_check(load("res://game/run_save.gd").read().is_empty(), "no run left")
			_app.act("@run")
		90:
			# Walk into a fight, get hit and die as an app in the middle of it.
			var run: Node = _app.run
			for cell: Vector2i in run.cells:
				if run.cells[cell]["type"] == "fight":
					run._enter(cell, Vector2i.ZERO)
					break
		100:
			var run: Node = _app.run
			_check(run.fighting(), "in a fight")
			run.kills += 3
			run.hero().hp = 70.0
			run.checkpoint()
			_before = {"at": run.at, "kills": run.kills - 3}
			_restart()
		110:
			_app.act("@continue")
		120:
			var run: Node = _app.run
			_check(run.at == _before["at"] and run.fighting(), "the fight starts over in the same room")
			_check(run.kills == _before["kills"], "kills of the broken fight are not counted")
			_check(run.hero().hp == 70.0, "the damage stays: %s" % run.hero().hp)
			_wipe()
			print("saves: errors=%d" % _errors)
			quit(_errors)
			return true
	return false
