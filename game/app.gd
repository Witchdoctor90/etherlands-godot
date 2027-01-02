extends Node
## Root of the game: shows menu screens and keeps the run alive underneath them.

## How many runs a day a rewarded ad can add essence to.
const ErrorBanner := preload("res://ui/error_banner.gd")
const Build := preload("res://game/build.gd")
const Edge := preload("res://game/edge.gd")
const Trainer := preload("res://game/trainer.gd")
const ESSENCE_ADS := 5
const Journal := preload("res://game/journal.gd")
const Unlocks := preload("res://game/unlocks.gd")
const Altar := preload("res://game/altar.gd")
const Variants := preload("res://game/variants.gd")
const Records := preload("res://game/records.gd")
const Weekly := preload("res://game/weekly.gd")
const Clock := preload("res://game/clock.gd")
## Screens that go by the time of the network, and the modes of a run that do.
const TIMED := ["DailyQuests", "DailyLogin", "DailyDeal", "SeasonPass"]
const TIMED_MODES := ["daily", "weekly"]
const Skins := preload("res://game/skins.gd")
const Talents_ := preload("res://game/talents.gd")
const RunSave := preload("res://game/run_save.gd")
const Screen := preload("res://ui/screen.gd")
const View := preload("res://ui/design_view.gd")
const Binders := preload("res://ui/binders.gd")
const Meta := preload("res://game/meta.gd")
const Lobby := preload("res://game/lobby.gd")
const Intro := preload("res://game/intro.gd")
const Season := preload("res://game/season.gd")
const KeyEditor := preload("res://game/key_editor.gd")
const Forge := preload("res://game/forge.gd")
const Difficulty := preload("res://game/difficulty.gd")
const Game := preload("res://game/game.gd")
const Services := preload("res://game/services.gd")
const FalseEnd := preload("res://game/false_end.gd")
const Talents := preload("res://game/talents.gd")

const DAILY_GEMS := 5

var screens: Dictionary
var run: Node
## The hall between runs, while the player is in it.
var lobby: Node
## The panel of cheats; null outside debug builds with the trainer.
var trainer: Node
var services := Services.new()
var stack: Array[String] = []
var _result: Dictionary = {}
var _revived := false
var _layer := CanvasLayer.new()
var _keys: Control
var _view: Control
var _backdrop := ColorRect.new()
## The screen on show and how deep it lay, to tell which way the next one comes in.
var _shown := ""
## Screens drawn with the layout of another.
const LAYOUTS := {"Mystic": "Captive", "Secret": "Captive", "Bets": "Oracle", "CurseOffer": "ConfirmQuit", "Forge": "Achievements", "Altar": "Achievements", "NewInPool": "HeroUnlocked", "Wardrobe": "Leaderboard", "TutorialOffer": "ConfirmQuit"}
## Screens that are states of one place: moving between them changes only a part.
const FAMILIES := {"SmithRoom": "smith", "SmithDone": "smith", "SettingsAudio": "settings", "SettingsGraphics": "settings",
	"SettingsControls": "settings", "SettingsAccount": "settings", "NewInPool": "pool", "Wardrobe": "wardrobe"}
var _depth := 0
var _had := 0
## Where the last tap on the screen before this one landed.
var _tap := Rect2()
## What the player has selected on the open screens (page, talent, mail...).
var picked: Dictionary = {}
## Numbers of the run that just ended.
var result: Dictionary:
	get:
		return _result
## Victories before the game asks to be rated.
const RATE_AFTER := 3
## The story, while it is on show.
var story: CanvasLayer
## The screen that waits for the time, "" when none does.
var wanted := ""
## Which rewarded ad is being watched.
var _ad := ""
## The guard plays dead: the screen of a victory is up, and it counts for nothing.
var feigned: CanvasLayer


func _ready() -> void:
	if OS.is_debug_build():
		add_child(ErrorBanner.new())
	if Build.trainer():
		trainer = Trainer.new()
		trainer.app = self
		add_child(trainer)
	# The pack's pointers on computers; phones have no cursor.
	Input.set_custom_mouse_cursor(SpriteLibrary.frame("cr-cur-arrow"))
	Input.set_custom_mouse_cursor(SpriteLibrary.frame("cr-cur-hand"), Input.CURSOR_POINTING_HAND)
	screens = JSON.parse_string(FileAccess.get_file_as_string("res://ui/screens.json"))
	_layer.layer = 10
	add_child(_layer)
	# Fills the sides of screens that are wider than the design.
	_backdrop.color = View.DARK
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_backdrop)
	get_viewport().size_changed.connect(_fit)
	get_tree().set_quit_on_go_back(false)
	Ads.rewarded.connect(_on_rewarded)
	Ads.offline.connect(_on_offline)
	Store.offline.connect(_on_offline)
	Store.prices_changed.connect(func() -> void:
		if current() == "GemStore":
			_show())
	Meta.today_stats()
	# A run that ended just before the app died is counted now.
	if RunSave.read().has("result"):
		abandon_saved()
	Store.gems_changed.connect(func(_total: int) -> void: _show())
	# Tests drive the game by a script of their own, and begin where they like.
	if get_tree().get_script() == null and not SaveGame.data.get("story_seen", false):
		_tell_story()
	else:
		open_menu()
	Season.refresh(self)
	Clock.sync(self, _on_time)


func current() -> String:
	return stack.back() if not stack.is_empty() else ""


func open(id: String) -> void:
	if id == "Loadout":
		# The page of weapons that holds the chosen one.
		picked.erase("arms")
	if SCREEN_SOUNDS.has(id):
		Sound.play(SCREEN_SOUNDS[id])
	assert(screens.has(id) or View.exists(LAYOUTS.get(id, id)), "Unknown screen: " + id)
	# The first time the way down is taken, the guided run is offered.
	if id == "Loadout" and not SaveGame.data.get("tutorial_seen", false) and int(SaveGame.data["runs"]) == 0:
		id = "TutorialOffer"
	if id in TIMED and not Clock.known():
		wanted = id
		id = "ConnectionLost"
	# One revive per run.
	if id == "ReviveOffer" and _revived:
		id = "RunStats"
	stack.append(id)
	_show()


func act(action: String) -> void:
	Sound.play("click")
	# Nothing on this screen does what it says.
	if feigned:
		feigned.press()
		return
	var command := action.get_slice(":", 0)
	var argument := action.get_slice(":", 1) if ":" in action else ""
	if _progress(command, argument, action):
		return
	match command:
		"@run":
			start_run()
		"@arena":
			start_arena()
		"@endless":
			start_endless()
		"@keys":
			_open_keys()
		"@train":
			start_training()
		"@room":
			# In by the door that faces the one just walked through.
			var back_door: Vector2i = {"heroes": Lobby.HEROES_DOOR, "arena": Lobby.ARENA_DOOR}[argument if argument != "hall" else _hall_room]
			_hall_spot = load("res://game/room.gd").entrance(back_door if argument == "hall" else -back_door)
			_hall_room = argument
			open_lobby()
		"@tutorial":
			SaveGame.data["tutorial_seen"] = true
			SaveGame.save()
			start_training("tutorial")
		"@no_tutorial":
			SaveGame.data["tutorial_seen"] = true
			SaveGame.save()
			# On the way down it was asked, and down the hero goes.
			stack[-1] = "Loadout"
			_show()
		"@leave_tutorial":
			open_lobby()
		"@continue":
			continue_run()
		"@abandon":
			abandon_saved()
			open_lobby()
		"@menu":
			open_menu()
		"@lobby":
			open_lobby()
		"@home":
			come_home()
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
			if current() != "HeroDetail":
				stack.pop_back()
				open("HeroDetail")
			else:
				_show()
		"@buy":
			Store.buy(argument)
		"@revive":
			if run and Store.spend(20):
				_revive()
		"@revive_ad":
			_watch_ad("revive")
		"@do":
			if run:
				_do(argument, action.get_slice(":", 2))
			else:
				open_menu()
		"@talent":
			Talents.learn(SaveGame.data["hero"], argument)
			picked.erase("talent")
			if current() == "UpgradeConfirm":
				stack.pop_back()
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


## Actions of the progress screens; true when the action was one of them.
func _progress(command: String, argument: String, action: String) -> bool:
	match command:
		"@claim":
			Meta.claim(argument)
		"@quest":
			Meta.claim_quest(argument)
		"@login":
			Meta.claim_login()
		"@season":
			Meta.season_collect()
		"@pro":
			if Meta.buy_pro():
				Sound.play("buy")
		"@deal":
			Sound.play("buy" if Meta.buy_deal() else "error")
		"@mail":
			picked["mail"] = argument
		"@mail_all":
			for id: String in Meta.mails:
				Meta.claim_mail(id)
			Sound.play("coin")
		"@locked":
			picked["hero"] = argument
			if current() != "HeroLocked":
				open("HeroLocked")
				return true
		"@unlock":
			if Meta.unlock(picked.get("hero", "mage")):
				_bought("hero", picked.get("hero", "mage"))
				Sound.play("buy")
				stack.pop_back()
				stack.append("HeroUnlocked")
		"@altar":
			var done := Altar.buy(argument)
			if done:
				_bought("altar", "%s %d" % [argument, Altar.rank(argument)])
			Sound.play("buy" if done else "error")
		"@variant":
			Sound.play("buy" if Variants.toggle(SaveGame.data["hero"]) else "error")
		"@outfit":
			# Whose it is follows from the outfit itself: the wardrobe shows those of all heroes.
			var whose := Skins.wearer(argument)
			var had := Skins.owned(argument)
			var done := Skins.dress(whose, argument)
			if done and not had:
				_bought("outfit", argument)
			Sound.play("buy" if done else "error")
			if lobby and whose == SaveGame.data["hero"]:
				lobby.dressed()
		"@own_clothes":
			Skins.put_on(argument, "")
			Sound.play("buy")
			if lobby and argument == SaveGame.data["hero"]:
				lobby.dressed()
		"@dresser":
			picked["dresser"] = argument
			picked.erase("look")
			picked.erase("form")
		"@look":
			picked["look"] = argument
			picked.erase("form")
		"@form":
			picked["form"] = not picked.get("form", false)
		"@wardrobe":
			picked["wardrobe"] = argument
		"@wear":
			Skins.wear(SaveGame.data["hero"], "" if argument == "own" else argument)
			Sound.play("buy")
			if lobby:
				lobby.dressed()
		"@altar_use":
			Sound.play("buy" if Altar.choose(argument) else "error")
		"@mastery":
			var done := Talents_.buy_mastery(SaveGame.data["hero"])
			if done:
				_bought("mastery", "%s %d" % [SaveGame.data["hero"], Talents_.mastery(SaveGame.data["hero"])])
			Sound.play("buy" if done else "error")
		"@copy_log":
			DisplayServer.clipboard_set(Journal.text())
			picked["copied"] = true
		"@difficulty":
			Difficulty.select(argument.to_int())
		"@forge":
			var done := Forge.forge(argument)
			if done:
				_bought("forge", argument)
			Sound.play("buy" if done else "error")
		"@clock":
			Clock.sync(self, _on_time)
			return true
		"@mode":
			SaveGame.data["mode"] = argument
			SaveGame.save()
		"@weapon_pick":
			Meta.choose_weapon(SaveGame.data["hero"], argument)
		"@carry":
			SaveGame.data["carry"] = argument
			SaveGame.save()
		"@pick_talent":
			picked["talent"] = argument
		"@newlist":
			picked["newlist"] = not picked.get("newlist", false)
		"@page":
			picked[argument] = action.get_slice(":", 2).to_int()
		"@flip":
			Meta.set_setting(argument, not Meta.setting(argument))
		"@set":
			Meta.set_setting(argument, str_to_var(action.get_slice(":", 2)))
		"@restore":
			Store.restore()
		"@privacy":
			OS.shell_open("https://witchdoctor90.github.io/etherlands-shared/privacy.html")
		"@story":
			_play_story()
		"@credits":
			OS.shell_open("https://github.com/Witchdoctor90/etherlands-godot/blob/main/CREDITS.md")
		"@rate":
			OS.shell_open("market://details?id=com.shadovvdev.etherlands")
			back()
			return true
		"@gift_ad":
			_watch_ad("gift")
		"@double_ad":
			_watch_ad("double")
		"@collection":
			picked["tab"] = argument
		"@entry":
			picked["entry"] = argument
			if current() != "CollectionEntry":
				open("CollectionEntry")
				return true
		"@keep_start":
			Meta.choose_weapon(SaveGame.data["hero"], argument)
			picked.erase("arms")
			stack.assign(["Main", "Loadout"])
		"@chest":
			picked["chest"] = argument.to_int()
		"@take_reward":
			# The choice made in the chest is final: nothing asks about it again.
			var offers: Array = _result.get("chest", [])
			if not offers.is_empty():
				var id: String = offers[picked.get("chest", 1)]
				Meta.gift(id)
				SaveGame.save()
			_after("RunChest")
		"@next":
			_after(current())
		_:
			return false
	_show()
	return true


func _bought(what: String, id: String) -> void:
	Journal.write("buy", {"what": what, "id": id, "left": int(SaveGame.data["essence"])})


## The order of the screens after a run; steps with nothing to show are skipped.
func _after(id: String) -> void:
	var next := ""
	match id:
		"RunRewards":
			next = "LevelUp" if _result.get("level_before", 1) < SaveGame.level_for(SaveGame.data["xp"]) else "RunChest"
		"LevelUp":
			# Also reachable from the dev list, outside a run.
			if _result.is_empty():
				stack.pop_back()
				_show()
				return
			next = "RunChest"
		"RunChest":
			next = "NewRecord" if _result.get("depth", 0) > _result.get("best_before", 0) else ""
	if next.is_empty():
		come_home()
	else:
		open(next)


func _watch_ad(kind: String) -> void:
	_ad = kind
	# The oath stands in for every ad.
	if Store.oath:
		_on_rewarded()
		return
	Ads.show_rewarded()


## Coins and experience of a finished run, once.
func _bank() -> void:
	_result["level_before"] = SaveGame.level_for(SaveGame.data["xp"])
	_result["best_before"] = SaveGame.data["best_floor"]
	_result["gems"] = _apply(_result, run.difficulty if run else 0)
	RunSave.clear()
	if Store.oath and int(_result.get("essence", 0)) > 0:
		_more_essence()
	# The three weapons of the reward chest.
	var pool: Array = Unlocks.weapons()
	pool.shuffle()
	_result["chest"] = pool.slice(0, 3)


func back() -> void:
	if feigned:
		return
	if is_instance_valid(story):
		story.finish()
		return
	if stack.size() > 1:
		stack.pop_back()
		_show()
	# The system back button leaves a room screen, never a finished run.
	elif run and _result.is_empty():
		resume()
	elif lobby:
		open_lobby()


func open_menu() -> void:
	_leave_hall()
	_end_run()
	_end_lobby()
	Sound.mood("menu")
	Sound.muffle(false)
	stack = ["Main"]
	_show()
	_tell_news()


## After a run the hero stands in the hall again, by the way down, and not in the main menu.
func come_home() -> void:
	_leave_hall()
	open_lobby()
	_tell_news()
	# What there is to tell covers the hall; closing it leads back there.
	if not stack.is_empty():
		lobby.set_active(false)


func _tell_news() -> void:
	# Asked once, when the game has been won often enough to have an opinion on.
	if int(SaveGame.data["wins"]) >= RATE_AFTER and not SaveGame.data.get("rated", false):
		SaveGame.data["rated"] = true
		SaveGame.save()
		open("RateGame")
	else:
		_announce()


## The network has told the time, or there is none to ask.
func _on_time(told: bool) -> void:
	if told:
		Meta.time_known()
	if current() == "ConnectionLost" and wanted != "":
		if told:
			stack.pop_back()
			if current() == wanted:
				_show()
			else:
				open(wanted)
		else:
			_show()
	elif told and current() in TIMED + ["Loadout"]:
		_show()


func _on_offline() -> void:
	wanted = ""
	if current() != "ConnectionLost":
		open("ConnectionLost")


## A toast for achievements completed since the last visit to the menu or the hall.
func _announce() -> void:
	var steps := Unlocks.fresh()
	if not steps.is_empty():
		picked["steps"] = steps
		Meta.save()
		open("NewInPool")
		return
	var fresh := Meta.fresh()
	if not fresh.is_empty():
		picked["toast"] = fresh[0]
		Meta.save()
		open("AchievementToast")


## The pictures of how it all began: once, when the game is opened for the first time, before the
## main menu. The menu is built in the dark that the story ends with.
func _tell_story() -> void:
	SaveGame.data["story_seen"] = true
	SaveGame.save()
	# Nothing of the menu music is heard before the story's own.
	Sound.score._quiet = 0.0
	_play_story()
	story.ended.connect(func() -> void:
		open_menu()
		Sound.score.again())


func _play_story() -> void:
	story = Intro.new()
	add_child(story)


## The room of the hall the player is in and where they stood, so that closing a screen
## brings them back there.
var _hall_room := "hall"
var _hall_spot := Vector2.ZERO


func _leave_hall() -> void:
	_hall_room = "hall"
	_hall_spot = Vector2.ZERO


## Walk about the hall; it is built anew, so that it shows what has just changed.
func open_lobby(from_training := false) -> void:
	_end_run()
	_end_lobby()
	Sound.mood("menu")
	Sound.muffle(false)
	stack.clear()
	_dismiss()
	_backdrop.hide()
	lobby = Lobby.new()
	if from_training:
		_leave_hall()
		_hall_spot = load("res://game/room.gd").entrance(Lobby.TRAINING_DOOR)
	lobby.place = _hall_room
	lobby.spot = _hall_spot
	lobby.chosen.connect(_on_lobby)
	add_child(lobby)


func _on_lobby(action: String) -> void:
	_hall_spot = lobby._hero.position
	if action != "@menu":
		lobby.set_active(false)
		stack.clear()
	act(action)


func _end_lobby() -> void:
	if lobby:
		lobby.queue_free()
		lobby = null


## The one place where a run becomes progress; a run already counted changes nothing.
## Returns the gems it paid.
func _apply(result: Dictionary, difficulty: int) -> int:
	var id: String = result.get("run_id", "")
	var mode: String = result.get("mode", "")
	var won: bool = result.get("won", false)
	# Runs without end pay no gems: their bosses come again and again.
	var gems: int = 0 if mode in ["arena", "endless"] else int(result.get("bosses", 0))
	var daily: bool = won and mode == "daily" and SaveGame.data.get("daily_won", "") != result.get("day", "")
	if daily:
		gems += DAILY_GEMS
	var week := int(result.get("week", 0))
	var weekly: bool = won and mode == "weekly" and not Weekly.won(week)
	if weekly:
		gems += Weekly.GEMS
	# Gems live in the account, which remembers the run by itself.
	if id != "":
		Store.grant("run:" + id, gems)
		if SaveGame.data.get("last_run", "") == id:
			return gems
	SaveGame.hold()
	SaveGame.data["last_run"] = id
	if mode == "arena":
		SaveGame.data["arena_best"] = maxi(int(SaveGame.data.get("arena_best", 0)), int(result.get("wave", 0)))
	if mode == "endless":
		SaveGame.data["endless_best"] = maxi(int(SaveGame.data.get("endless_best", 0)), int(result.get("reached", 0)))
	if won and mode == "" and difficulty > int(SaveGame.data.get("cleared", -1)):
		result["bonus"] = Altar.first_win(difficulty)
	Journal.write("run", result.merged({"difficulty": difficulty}))
	Meta.count("runs")
	Meta.count("playtime", result.get("seconds", 0))
	Meta.season_xp(100 + 40 * result.get("bosses", 0) + result.get("kills", 0))
	if weekly:
		result["bonus"] = Weekly.ESSENCE
	if won and mode == "weekly":
		Weekly.finish(week, int(result.get("seconds", 0)))
	Records.add(result, difficulty)
	SaveGame.finish_run(result, won)
	if won:
		match mode:
			"":
				Difficulty.won(difficulty)
			"rush":
				var best: int = SaveGame.data.get("rush_time", 0)
				if best == 0 or result.get("seconds", 0) < best:
					SaveGame.data["rush_time"] = result.get("seconds", 0)
			"daily":
				SaveGame.data["daily_won"] = result.get("day", "")
	SaveGame.release()
	return gems


## A run left in the file that will not go on: it counts as it stood.
func abandon_saved() -> void:
	var saved := RunSave.read()
	if saved.is_empty():
		return
	var result: Dictionary = saved.get("result", {})
	if result.is_empty():
		result = RunSave.result_of(saved)
	_apply(result, saved.get("difficulty", 0))
	RunSave.clear()


func continue_run() -> void:
	var saved := RunSave.read()
	if saved.is_empty() or saved.has("result"):
		abandon_saved()
		open_lobby()
		return
	_start(saved)


func start_run() -> void:
	if SaveGame.data.get("mode", "") in TIMED_MODES and not Clock.known():
		wanted = "Loadout"
		open("ConnectionLost")
		return
	abandon_saved()
	_start({})


func start_arena() -> void:
	abandon_saved()
	_start({"mode": "arena"}, true)


func start_endless() -> void:
	abandon_saved()
	_start({"mode": "endless"}, true)


## The button editor lies over the settings it was opened from.
func _open_keys() -> void:
	if _keys:
		return
	var over := CanvasLayer.new()
	over.layer = 20
	_keys = KeyEditor.new()
	_keys.closed.connect(_close_keys)
	over.add_child(_keys)
	add_child(over)


func _close_keys() -> void:
	_keys.get_parent().queue_free()
	_keys = null


## The training room or the guided run: nothing of them is kept, and a saved run stays
## as it was.
func start_training(mode := "training") -> void:
	_leave_hall()
	_end_run()
	_end_lobby()
	Sound.muffle(false)
	run = Game.new()
	run.hero_id = SaveGame.data["hero"]
	run.mode = mode
	run.interact.connect(_on_interact)
	run.pause_requested.connect(pause)
	# Deferred: the run that says so is freed by the way out.
	run.tutorial_ended.connect(open_lobby, CONNECT_DEFERRED)
	services.run = run
	run.services = services
	add_child(run)
	resume()


## A fresh run, or the saved one from where it stood.
func _start(saved: Dictionary, fresh := false) -> void:
	_leave_hall()
	_end_run()
	_end_lobby()
	Sound.muffle(false)
	run = Game.new()
	# "fresh" names only the mode of a new run.
	run.resume_data = {} if fresh else saved
	run.hero_id = saved.get("hero_id", SaveGame.data["hero"])
	run.mode = saved.get("mode", SaveGame.data.get("mode", ""))
	# One life where there is a record to beat.
	_revived = saved.get("revived", false) or run.mode in ["arena", "endless"]
	run.revived = _revived
	run.finished.connect(_on_finished)
	run.feigned.connect(_on_feigned)
	run.pause_requested.connect(pause)
	run.interact.connect(_on_interact)
	services.run = run
	run.services = services
	add_child(run)
	if not saved.is_empty() and not fresh:
		resume()
		return
	run.checkpoint()
	# A gifted weapon lasts for one run; a forged one stays chosen.
	if not run.mode in ["daily", "weekly"]:
		Meta.spend_gift(run.hero_id)
	resume()


## Screens that have a sound of their own when they open.
const SCREEN_SOUNDS := {"LevelUp": "levelup", "Achievements": "achievement", "DailyQuests": "quest", "RunChest": "chest", "Pause": "menu"}


func _on_interact(id: String) -> void:
	run.set_active(false)
	Sound.muffle(true)
	stack.clear()
	open(id)


func _do(command: String, argument: String) -> void:
	var next: String = services.act(command, argument)
	run.checkpoint()
	if next == "MerchantBroke":
		# Said over the screen the player is on: the smith's customer stays at the smith's.
		picked["broke"] = true
		_show()
	elif next.is_empty():
		resume()
	elif next in ["SmithDone", "Boon"]:
		stack.clear()
		open(next)
	elif next == current():
		_show()
	else:
		open(next)


func pause() -> void:
	# The run is already won: only the last words are left.
	if run.is_over():
		return
	# Leaving the training room needs no menu: there is nothing to keep or to give up.
	if run.mode == "training":
		open_lobby(true)
		return
	run.checkpoint()
	# That may have settled the last fight of the run.
	if run.is_over():
		return
	run.set_active(false)
	Sound.muffle(true)
	stack.clear()
	open("Pause")


func resume() -> void:
	# Room screens can be opened from the dev list without a run.
	if not run:
		open_menu()
		return
	stack.clear()
	_dismiss()
	_backdrop.hide()
	run.set_active(true)
	Sound.muffle(false)


func _on_finished(won: bool) -> void:
	Sound.mood("victory" if won else "defeat")
	_result = run.stats()
	_result["won"] = won
	# Nothing is offered to whoever the guard has burnt: this death belongs to the story.
	if run.finale and run.finale.burning:
		_revived = true
	run.set_active(false)
	Sound.muffle(not won)
	# Kept until it is counted: a kill on these screens loses nothing.
	RunSave.write({"result": _result, "difficulty": run.difficulty})
	stack.clear()
	open("RunVictory" if won else "RunDefeat")


## The guard has only played dead. The same screen, with true numbers; nothing is counted, paid or
## written, and the saved run stays as it was.
func _on_feigned(known: bool) -> void:
	Sound.mood("victory")
	_result = run.stats()
	_result["won"] = true
	_result["essence"] += run.heart_essence()
	run.set_active(false)
	Sound.muffle(false)
	stack.clear()
	open("RunVictory")
	feigned = FalseEnd.new()
	feigned.app = self
	feigned.known = known
	feigned.over.connect(_on_unmasked)
	add_child(feigned)


func _on_unmasked() -> void:
	_drop_feigned()
	_result = {}
	resume()
	run.finale.unmasked()


func _drop_feigned() -> void:
	if feigned:
		feigned.queue_free()
		feigned = null


func _on_rewarded() -> void:
	match _ad:
		"revive":
			if current() == "ReviveOffer":
				_revive()
		"gift":
			Meta.daily()["gift"] = true
			Meta.give("gems", 5)
			Meta.give("essence", 50)
			_show()
		"double":
			# A quarter more essence, a few times a day.
			if not _result.is_empty() and not _result.get("doubled", false) and int(Meta.daily().get("ads", 0)) < ESSENCE_ADS:
				Meta.daily()["ads"] = int(Meta.daily().get("ads", 0)) + 1
				_more_essence()
				_show()
	_ad = ""


## A quarter of what the run brought, on top of it.
func _more_essence() -> void:
	var more := ceili(_result.get("essence", 0) * 0.25)
	_result["doubled"] = true
	_result["extra"] = more
	Meta.give("essence", more)


func _revive() -> void:
	if not run:
		return
	_revived = true
	_result = {}
	run.revived = true
	run.revive()
	run.checkpoint()
	resume()


func _end_run() -> void:
	_drop_feigned()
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
	values.merge({"floor": "1-1", "kills": 0, "run_coins": 0, "essence": 0, "time": "00:00", "kept": 0}, false)
	if not _result.is_empty():
		values.merge(_result, true)
	elif run:
		values.merge(run.stats(), true)
	if not _result.is_empty():
		values["kept"] = _result.get("essence", 0) + _result.get("bonus", 0)
	return values


func _show() -> void:
	# The screen of a feigned victory stands as it is, whatever else asks for a new one.
	if stack.is_empty() or feigned:
		return
	# The run counts once, when its statistics appear.
	if current() == "RunStats" and _result.has("won") and not _result.has("saved"):
		# Marked first: adding gems refreshes the screen, which comes back here.
		_result["saved"] = true
		_bank()
	if _view:
		_tap = _view.tapped() if _view is View else Rect2()
		_view.queue_free()
		_view = null
	var id := current()
	_backdrop.show()
	# The strange spirit and the coin stash talk through the captive's dialog; the
	# floor chest looks like the reward chest.
	var layout: String = LAYOUTS.get(id, id)
	if View.exists(layout):
		var view := View.new()
		view.setup(layout)
		view.chosen.connect(act)
		view.slid.connect(_slide)
		_view = view
		_layer.add_child(view)
		Binders.apply(id, view, self)
		view.queue_redraw()
	else:
		_placeholder(id)
	_fit()
	var same: bool = id == _shown or (FAMILIES.has(id) and FAMILIES.get(_shown, "") == FAMILIES[id])
	if not same:
		_arrive(id)
		if _view is View:
			_view.enter()
	elif _view is View and _wealth() < _had and _tap.has_area():
		_view.flash(_tap)
	_had = _wealth()
	_shown = id
	_depth = stack.size()


## What there is to spend; less of it on the same screen means a purchase.
func _wealth() -> int:
	return int(Meta.data()["essence"]) + Store.gems + (run.coins if run else 0)


## A new screen slides in: from the right going deeper, from the left going back,
## from below when it is a popup or the first one over the game.
func _arrive(id: String) -> void:
	var from := Vector2(36, 0) if stack.size() >= _depth else Vector2(-36, 0)
	if _shown == "" or screens.get(id, {}).get("popup", false):
		from = Vector2(0, 28)
	var rest := _view.position
	_view.position = rest + from
	_view.modulate.a = 0.0
	var motion := _view.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(_view, "position", rest, 0.18)
	motion.tween_property(_view, "modulate:a", 1.0, 0.14)
	if _shown == "":
		_backdrop.modulate.a = 0.0
		motion.tween_property(_backdrop, "modulate:a", 1.0, 0.14)


## The last screen sinks away over the game that is already going on.
func _dismiss() -> void:
	if _view:
		var old := _view
		_view = null
		old.process_mode = Node.PROCESS_MODE_DISABLED
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var motion := create_tween().set_parallel()
		motion.tween_property(old, "modulate:a", 0.0, 0.12)
		motion.tween_property(old, "position", old.position + Vector2(0, 16), 0.12)
		motion.chain().tween_callback(old.queue_free)
	_shown = ""
	_depth = 0


## Screens without a design: the floor chest and the developer list.
func _placeholder(id: String) -> void:
	var data: Dictionary = screens.get(id, {})
	if run:
		var live: Dictionary = services.screen(id)
		if not live.is_empty():
			data = live
	if id == "DevIndex":
		data = {"title": "All screens", "lines": [], "sprite": "", "popup": false, "buttons": [["Back", "@back"], ["Plugin test", "@plugin_test"]]}
		for other: String in screens:
			if other != "DevIndex":
				data["buttons"].append([other, other])
	_view = Screen.new()
	_view.setup(data, _values())
	_view.chosen.connect(act)
	_layer.add_child(_view)


## A slider being dragged ("@slide:key"): the screen stays, only the setting moves.
func _slide(action: String, value: float) -> void:
	Meta.set_setting(action.get_slice(":", 1), value)
	Sound.apply_volume()


## The design is 844x390: it is scaled to the window and centred.
func _fit() -> void:
	if not _view or not _view is View:
		if _view:
			_view.scale = Vector2.ONE
		return
	var space := get_viewport().get_visible_rect().size
	var times := minf((space.x - 2 * Edge.inset(get_viewport())) / View.SIZE.x, space.y / View.SIZE.y)
	_view.scale = Vector2.ONE * times
	_view.position = (space - View.SIZE * times) / 2


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	# A phone call or a switch to another app pauses the run.
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_inside_tree():
		Clock.sync(self, _on_time)
	elif what == NOTIFICATION_APPLICATION_PAUSED and run:
		run.checkpoint()
		if stack.is_empty():
			pause()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()


func _go_back() -> void:
	if _keys:
		_close_keys()
		return
	if trainer and trainer.is_open():
		trainer.close()
	elif stack.is_empty():
		if run:
			pause()
		elif lobby:
			open_menu()
	elif stack.size() == 1 and current() == "Main":
		get_tree().quit()
	elif current() == "Pause":
		resume()
	else:
		back()
