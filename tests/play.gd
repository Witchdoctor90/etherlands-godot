extends SceneTree
## godot --headless --fixed-fps 60 -s tests/play.gd : walks the menus and plays a run with a bot.

var _app: Node
var _frame := 0
var _errors := 0
const Room := preload("res://game/room.gd")
var View: GDScript
var _rooms := ["Bets", "CurseOffer", "FloorChest", "SmithRoom", "Oracle", "Captive", "Mystic", "Secret", "Boon"]
var _used := {}
var _shots := {200: "run", 700: "room"}


func _initialize() -> void:
	View = load("res://ui/design_view.gd")
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_check_links()
	if _frame == 20:
		# It has met the guard before: the first meeting is no fight (tests/finale.gd).
		root.get_node("SaveGame").data["guard"] = {"met": true, "gift": true}
		_app.act("@run")
		# The bot is not a good player: it gets extra damage and cannot die.
		_app.run.damage_bonus = 4.0
		# Nor can it find a way round ponds, so it wades through them.
		_app.run._hero.collision_mask = 1
	if _app.run and _app.stack.is_empty():
		_app.run._hero.hp = _app.run._hero.max_hp
		_bot()
	elif _app.run and _app.current() in _rooms:
		_use_room()
	if _app.run and _app.run.finale and _app.run.finale._world:
		_app.run._controls.direction = Vector2(1.0 if _app.run.finale._world.has_method("over_hole") else sin(_frame / 50.0), 0)
		_app.run.finale.jump()
	if _frame == 90:
		_app.run.pause_requested.emit()
		_check(_app.current() == "Pause", "pause screen")
	if _frame == 93:
		_app.act("@resume")
		_check(_app.stack.is_empty(), "resume")
	if _app.run and _app.run._boss and _app.run._boss.is_awake() and not _shots.has("boss"):
		_shots["boss"] = _frame + 120
	for key: Variant in _shots.duplicate():
		var shot: Variant = _shots[key]
		if key is int and key == _frame and DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("/tmp/shot_%s.png" % shot)
		elif key is String and shot == _frame and DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("/tmp/shot_%s.png" % key)
	if _app.feigned:
		# The victory that is none (tests/finale.gd): its button only wakes him.
		_app.act("RunStats")
		return false
	if _app.current() == "RunVictory":
		var run_stats: Dictionary = _app.run.stats()
		print("run: ", run_stats, " rooms used: ", _used.keys(), " powers: ", _app.run.boons)
		_check(_app.run.boons.size() >= 4, "a power after every floor boss but the last")
		# The whole chain of screens after a run, by their own buttons.
		var steps := []
		for i in 12:
			var id: String = _app.current()
			steps.append(id)
			if id in ["", "Main", "NewInPool", "RateGame", "AchievementToast"]:
				break
			_app.act({"RunVictory": "RunStats", "RunStats": "RunRewards", "RunChest": "@take_reward", "NewRecord": "@home"}.get(id, "@next"))
		print("after the run: ", steps)
		if _app.current() != "":
			_app.act("@back")
		_check(_app.current() == "" and _app.lobby != null and _app.lobby.visible and _app.run == null, "back in the hall: " + _app.current())
		return _finish("victory")
	if _frame > 200000:
		print("stuck at ", _app.run.stats() if _app.run else {}, " screen ", _app.current())
		if _app.run:
			print(_app.run.hero().position, " ", _app.run.hero().weapon["id"], " ", _app.run.cells[_app.run.at]["type"], " enemies ",
				_app.run.enemies().map(func(e: Node2D) -> Array: return [e.position, e.hp]))
		return _finish("timeout")
	return false


## Walks to the nearest unfinished room and through its door.
func _bot() -> void:
	var run: Node = _app.run
	var hero: Vector2 = run._hero.position
	var goal: Vector2 = Room.SIZE / 2 + Vector2.from_angle(_frame / 40.0) * 70
	# Goes after the closest enemy, as near as the weapon needs.
	var close: float = minf(run._hero.weapon["reach"] * 0.6, 90.0)
	var nearest: Node2D = null
	for enemy: Node2D in run.enemies():
		if nearest == null or hero.distance_to(enemy.position) < hero.distance_to(nearest.position):
			nearest = enemy
	if nearest:
		goal = nearest.position + nearest.position.direction_to(hero).rotated(0.5) * close
	run._controls.held = not run.enemies().is_empty()
	if run._hero.energy < run._hero.weapon["energy"]:
		run._hero.switch_weapon()
	if run._portal:
		goal = run._portal.position
		if not run._portal_armed and hero.distance_to(goal) < 30:
			goal += Vector2(0, 60)
	elif not run._room.locked:
		var info: Dictionary = run.cells[run.at]
		if run._reward:
			goal = run._reward.position
		elif run._stall and not info["used"]:
			# Buys one thing for good and goes on.
			var slot: int = 0 if run._stall.kind == "merchant" else 2
			goal = run._stall.PLACE + Vector2(run._stall._slots[slot], 14)
			if run._focus.get("slot", -1) == slot:
				run.coins += 500
				run.use()
				_used[run._stall.kind] = true
				info["used"] = true
				_check(run.services.wares()[slot]["sold"], "bought at the %s's" % run._stall.kind)
		elif run._feature and not info["used"]:
			goal = run._feature.position
			if run._focus.get("kind") == "feature":
				run.use()
				info["used"] = true
		else:
			var direction: Vector2i = _route()
			var side := (hero - Room.SIZE / 2).dot(Vector2(direction.y, direction.x))
			var door := Room.entrance(direction)
			goal = door + Vector2(direction) * 24 if absf(side) < 10 and run._room.sees(hero, door) else door
	var heading := hero.direction_to(goal)
	# Round the walls: to a foe it cannot see, and to anything else behind cover.
	if nearest and not run._portal:
		if not run._room.walks(hero, nearest.position):
			heading = run._room.way(hero, nearest.position)
	elif not run._room.walks(hero, goal):
		heading = run._room.way(hero, goal)
	run._controls.direction = heading if hero.distance_to(goal) > 2 else Vector2.ZERO


func _route() -> Vector2i:
	var cells: Dictionary = _app.run.cells
	var start: Vector2i = _app.run.at
	var first := {start: Vector2i.ZERO}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var info: Dictionary = cells[cell]
		# The boss comes last, so that every other room gets visited.
		if cell != start and not info["visited"] and not info["type"] in ["mini", "boss"]:
			return first[cell]
		for direction: Vector2i in info["doors"]:
			if not first.has(cell + direction):
				first[cell + direction] = direction if cell == start else first[cell]
				queue.append(cell + direction)
	for cell: Vector2i in first:
		if cells[cell]["type"] in ["mini", "boss"] and cell != start:
			return first[cell]
	return Vector2i.ZERO


## Takes the first offer of a special room.
func _use_room() -> void:
	var id: String = _app.current()
	var data: Dictionary = _app.services.screen(id)
	var target: String = data["buttons"][0][1]
	_used[id] = true
	_app.run.coins += 500
	_app.act(target)
	if not _app.stack.is_empty():
		_app.act("@resume")


## Every tap on every design screen leads somewhere that exists, and every screen of
## the design is reachable.
func _check_links() -> void:
	var seen := {}
	var queue := ["Main", "Pause", "RunVictory", "RunDefeat", "Loading", "LevelUp", "DailyDeal", "RateGame",
		"AchievementToast", "ConnectionLost", "HeroUnlocked",
		# Opened from the hall and by a card too dear to unlock.
		"Altar", "HeroLocked", "NotEnoughCoins",
		# Opened by walking up to something in a room, or after buying there.
		"SmithRoom", "Oracle", "Captive", "Boon", "SmithDone",
		# The chain after a run, and screens that need progress to be offered.
		"RunChest", "NewRecord", "UpgradeConfirm", "CollectionEntry"]
	for id: String in queue:
		seen[id] = true
	while not queue.is_empty():
		var id: String = queue.pop_back()
		_app.stack.assign(["Main", id])
		_app._show()
		var taps: Array = _app._view.nodes(func(n: Dictionary) -> bool: return n.has("on"))
		_check(id == "Loading" or not taps.is_empty(), id + ": nothing to tap")
		for node: Dictionary in taps:
			var target := str(node["on"])
			if target.begins_with("@tab:"):
				target = target.get_slice(":", 1)
			elif target.begins_with("@hero:"):
				target = "HeroDetail"
			elif target.begins_with("@locked:"):
				target = "HeroLocked"
			elif target.begins_with("@entry:"):
				target = "CollectionEntry"
			elif target.begins_with("@"):
				continue
			var known: bool = _app.screens.has(target) or View.exists(target) or _app.LAYOUTS.has(target)
			_check(known, "%s: missing %s" % [id, target])
			if View.exists(target) and not seen.has(target):
				seen[target] = true
				queue.append(target)
	for file: String in DirAccess.get_files_at("res://ui/design"):
		if file.ends_with(".json"):
			_check(seen.has(file.get_basename()), "unreachable: " + file)
	print("design screens reached: ", seen.size())
	_app.open_menu()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr("FAIL ", message)


func _finish(how: String) -> bool:
	print("%s: screens=%d frames=%d errors=%d" % [how, _app.screens.size(), _frame, _errors])
	quit(1 if _errors or how != "victory" else 0)
	return true
