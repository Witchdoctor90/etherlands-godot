extends SceneTree
## The story told without words, what freed bosses say, and the price of a lost bet.

var _frame := 0
var _errors := 0
var _music := 0.0
var _app: Node
var _coins := 0.0


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


## Every picture, figure and sound of the story is there, and its words can be read.
func _tell(pages: Array) -> void:
	var Sprites: GDScript = load("res://scripts/sprite_library.gd")
	for page: Dictionary in pages:
		_check(not Sprites.entry(page["art"]).is_empty(), "picture " + page["id"])
		_check(page.get("say", "").length() <= 80, "short words " + page["id"])
		_check(page["play"] in ["loop", "once", "pingpong", "still", "turn", "burst"], "motion " + page["id"])
		_check(ResourceLoader.exists("res://assets/audio/Story/%s-fx.ogg" % page["id"]), "effects of " + page["id"])
		if page.get("say", "") != "":
			var line: AudioStream = load("res://assets/audio/Story/%s.ogg" % page["id"])
			_check(line and page["voice"] + line.get_length() <= page["seconds"] + 0.05, "time to tell " + page["id"])
		_check(absf(page["music"] - _music) < 0.02, "the music goes on without a gap at " + page["id"])
		_music = page["music"] + page["seconds"]
		for layer: Dictionary in page.get("layers", []):
			for sprite: String in layer.get("change", [layer.get("sprite", "")]):
				_check(not Sprites.entry(sprite).is_empty(), "figure %s of %s" % [sprite, page["id"]])


func _process(_delta: float) -> bool:
	_frame += 1
	var save: Node = root.get_node("SaveGame")
	var data: Node = root.get_node("Data")
	match _frame:
		3:
			_app.stack.clear()
			_app._tell_story()
			_check(is_instance_valid(_app.story) and _app.current() == "", "the story comes before the menu")
		20:
			var story: CanvasLayer = _app.story
			var pages: int = story.PAGES.size()
			_check(pages > 20, "the whole story")
			_tell(story.PAGES)
			for i in pages - 1:
				story.turn()
			_check(story.page == pages - 1, "every picture")
			story.turn()
			_check(is_instance_valid(_app.story) and _app.current() == "", "the gate is entered first")
		100:
			_check(_app.current() == "Main", "the menu is there while the dark opens")
			_check(root.get_node("Sound").score.track == "elve" and root.get_node("Sound").score.position_of_current() < 2.0, "and its hymn begins")
		140:
			_check(not is_instance_valid(_app.story) and save.data["story_seen"], "over after the last picture")
			_app.act("@lobby")
			_check(not is_instance_valid(_app.story) and _app.lobby != null, "the hall opens without it")
			_app.act("@story")
			_check(is_instance_valid(_app.story), "told again from the settings")
			_app.story.finish()
		210:
			_check(not is_instance_valid(_app.story) and _app.lobby != null, "it leaves the hall as it was")
			var Freed: GDScript = load("res://game/freed.gd")
			var Sprites: GDScript = load("res://scripts/sprite_library.gd")
			for id: String in data.bosses:
				if data.bosses[id]["kind"] != "boss":
					continue
				for hero: String in data.heroes:
					var talk: Array = Freed.talk(id, hero)
					_check(not talk.is_empty(), "a line for " + id)
					for line: Array in talk:
						_check(not Sprites.entry(line[0]).is_empty() and line[2] != "" and line[2].length() <= 88, "face and words " + id)
				_check(not Sprites.entry("boss-%s-peace-idle" % id).is_empty(), "peaceful " + id)
			for hero: String in data.heroes:
				var own: String = Freed.OWN.get(hero, "")
				_check(own != "" and Freed.talk(own, hero)[0][2] != Freed.LINES[own][0], "own boss of " + hero)
			_app.act("@run")
		220:
			var run: Node = _app.run
			run.coins = 90.0
			run.essence = 10
			# x1.3: a hundred earned under the bet would bring thirty, so losing costs thirty.
			run.pact.accept("loyal")
			run.essence = 110
			run.pact.swapped()
			_check(run.bet.get("lost", false) and run.essence == 110, "lost, not yet settled")
			_check(run.stats()["essence"] == 80, "owed if the run ends now: %s" % run.stats()["essence"])
			run.pact.judge()
			_check(run.contract == "failed" and run.essence == 80, "the bookie takes thirty: %d" % run.essence)
			_check(is_equal_approx(run.coins, 90.0), "coins stay")
			run.cells[run.at]["type"] = "boss"
			run._spawn_boss("boss", "knight")
			run._boss.hp = 0.0
		590:
			var run: Node = _app.run
			_check(run._hud.talking() and run._farewell != null, "the beaten boss speaks before it falls")
		2200:
			_check(not _app.run._hud.talking(), "and falls silent")
			_check(_app.run._farewell == null and _app.run._camera.get_parent() == _app.run.hero(), "gone, and the camera is back")
			print("story: errors=%d" % _errors)
			quit(1 if _errors > 0 else 0)
	return false
