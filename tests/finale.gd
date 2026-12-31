extends SceneTree
## The guard: the first meeting burns, the seraph gives, the fight goes through all its scenes to a
## victory, what he remembers, and that every wide blow leaves somewhere to stand.

const Rider := preload("res://tools/bots/rider.gd")
const HALL := Rect2(20, 20, 440, 248)
var _errors := 0
var _app: Node
var _save: Node
var _finale: GDScript
## The hero is kept alive while the scenes are gone through.
var _kept := false


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)
	_go()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _frames(count: int) -> void:
	for i in count:
		if _kept and is_instance_valid(_app.run):
			_app.run._hero.hp = _app.run._hero.max_hp
		await physics_frame


## Waits for something, but not for ever.
func _until(what: Callable, seconds: float, name: String) -> void:
	for i in int(seconds * 60):
		if _kept and is_instance_valid(_app.run):
			_app.run._hero.hp = _app.run._hero.max_hp
		if what.call():
			return
		await physics_frame
	_check(false, "waited in vain: " + name)


func _to_heart() -> Node:
	_app.act("@run")
	var run: Node = _app.run
	run.floor_number = 5
	run.stage = 2
	run._next_stage()
	return run


func _go() -> void:
	await _frames(3)
	_save = root.get_node("SaveGame")
	_finale = load("res://game/finale.gd")
	_save.data["tutorial_seen"] = true
	_save.data["runs"] = 20
	_save.data.erase("guard")
	_words_can_be_read()
	_blows_leave_room()
	_weight_can_be_left()
	_curtains_judge()
	_rules_can_be_kept()
	_places_can_be_kept()
	await _first_meeting()
	await _gift()
	await _fight()
	await _defeat()
	print("finale: errors=%d" % _errors)
	quit(_errors)


## Short lines, several for each moment, and none that comes apart beyond reading.
func _words_can_be_read() -> void:
	var words: GDScript = load("res://game/guard_words.gd")
	for table: Dictionary in [words.WORDS, words.SERAPH]:
		for moment: String in table:
			for lines: Array in table[moment]:
				for line: String in lines:
					_check(line.length() <= words.LONGEST, "too long: " + line)
	for moment: String in words.WORDS:
		_check(words.WORDS[moment].size() >= 2, "one way to say " + moment)
	for kind: String in words.BARKS:
		for line: String in words.BARKS[kind]:
			_check(line.length() <= words.LONGEST, "too long: " + line)
			for i in 20:
				_check(absi(words.slur(line, 4).length() - line.length()) <= 4, "unreadable: " + line)
	_check(words.slur("remember", 2) == "remember", "his first voice is whole")
	var last := {}
	var before: Variant = null
	for i in 20:
		var now: Variant = words.pick([1, 2, 3], "x", last)
		_check(now != before, "said twice in a row")
		before = now


## From wherever the hero stands when a wide blow is announced there is a place to reach.
func _blows_leave_room() -> void:
	var omen: GDScript = load("res://game/omen.gd")
	for kind: String in ["cuts1", "cuts2", "cuts3", "crush", "mirror", "grab", "talon", "arm", "reach"]:
		var row: Dictionary = omen.KINDS[kind]
		var blow: Node2D = omen.new()
		blow.kind = kind
		blow.position = {"crush": Vector2(132, 132), "mirror": Vector2(240, 146)}.get(kind, Vector2(240, 144))
		blow.scale = Vector2.ONE * float({"crush": 1.45, "grab": 1.6, "talon": 1.25, "arm": 1.6, "reach": 1.6}.get(kind, 1.0))
		var safe: Array[Vector2] = []
		for x in range(24, 460, 6):
			for y in range(24, 266, 6):
				var spot := Vector2(x, y)
				if not range(row["bite"][0], row["bite"][1] + 1).any(func(frame: int) -> bool: return blow.contains(spot, [row["sprite"], frame])):
					safe.append(spot)
		_check(safe.size() > 200, "%s leaves %d places" % [kind, safe.size()])
		# A hero covers some 80 pixels a second, and has the warning and a dash.
		var reach := 78.0 * float(row["warn"]) * 0.75 + 45.0
		var lost := 0
		for x in range(24, 460, 24):
			for y in range(24, 266, 24):
				if not safe.any(func(spot: Vector2) -> bool: return spot.distance_to(Vector2(x, y)) < reach):
					lost += 1
		_check(lost == 0, "%s cannot be left in time from %d places" % [kind, lost])
		blow.free()


## The swing of his arm and of his scythe: the way out from the worst place, for the slowest hero on foot.
func _weight_can_be_left() -> void:
	var guard: GDScript = load("res://game/guard.gd")
	for row: Array in [[192.0, 0.62, guard.CLAW_WARN], [176.0, 0.64, 1.1]]:
		var worst := 0.0
		for r in range(35, int(row[0])):
			worst = maxf(worst, minf(row[0] - r, r * sin(row[1])))
		_check(worst / 78.0 + 0.2 < row[2], "a swing of %d needs %.2f s" % [row[0], worst / 78.0 + 0.2])
	_check((236.0 - 84.0) / 2.0 / 78.0 + 0.2 < 1.4, "the scythe can be left")


## He goes, his limbs come; what is done to them is felt by him; when all are broken he comes back.
func _turns(final: Node, guard: Node2D, run: Node) -> void:
	guard.halt()
	guard.go()
	_check(guard.away and guard.guarded() and not guard.is_awake(), "he is gone")
	var before: float = guard.hp
	guard.hit(500.0, Vector2.ZERO)
	_check(guard.hp == before, "and cannot be hurt")
	_check(final._limbs.size() >= 3 and not final.wide(), "his limbs come, the camera is near")
	await _until(func() -> bool: return final._limbs.any(func(limb: Node2D) -> bool: return limb.is_awake()), 5, "one can be struck")
	for limb: Node2D in final._limbs.duplicate():
		await _until(func() -> bool: return not is_instance_valid(limb) or limb.is_awake() or limb.state == "gone", 8, "each of them")
		if is_instance_valid(limb) and limb.is_awake():
			guard._budget = INF
			before = guard.hp
			run.combat.strike(limb, limb.max_hp * 1.2, Vector2.ZERO)
			_check(guard.hp < before and limb.state == "broken", "a limb breaks, and he feels it")
	await _until(func() -> bool: return guard.turn == "great" and final._limbs.is_empty(), 5, "he comes at once")
	_check(guard.is_awake() and final.wide(), "the whole of him")
	guard.bare()
	_check(guard._open_left > 2.0, "with his chest bare he can be hurt more")
	guard.leave()
	await _until(func() -> bool: return guard.away, 2, "and goes again")


func _curtains_judge() -> void:
	var curtain: GDScript = load("res://game/curtain.gd")
	var hero: Node2D = load("res://game/hero.gd").new()
	root.add_child(hero)
	hero.setup("knight")
	for kind: String in ["stop", "run"]:
		for moving: bool in [false, true]:
			var wall: Node2D = curtain.new()
			wall.kind = kind
			root.add_child(wall)
			hero.hp = hero.max_hp
			hero._hurt_left = 0.0
			hero.position = Vector2(240, 140)
			hero.velocity = Vector2(60, 0) if moving else Vector2.ZERO
			# A dash is no way through it.
			hero._dodge_left = 0.2 if moving else -1.0
			for i in 400:
				if not wall.step(1.0 / 60, hero):
					break
			_check((hero.hp < hero.max_hp) == (moving == (kind == "stop")), "%s while %s" % [kind, "moving" if moving else "standing"])
			wall.queue_free()
	hero.queue_free()


## The long blows can be come through on foot by the slowest hero, from anywhere, without a dash.
func _rules_can_be_kept() -> void:
	var hero: Node2D = load("res://game/hero.gd").new()
	root.add_child(hero)
	hero.setup("priest")
	var guard: Node2D = load("res://game/guard.gd").new()
	guard.max_hp = 1000.0
	for tempo: float in [1.0, 1.24]:
		for start: Vector2 in [Vector2(30, 40), Vector2(240, 200), Vector2(450, 260), Vector2(300, 150)]:
			hero.position = start
			for hours: bool in [false, true]:
				var dial: Node2D = load("res://game/dial.gd").new()
				dial.backwards = hours
				_come_through(dial, hero, tempo, "twelve")
			for row: Array in [[2, 0.75], [2, 0.6], [2, 0.5], [3, 0.5], [3, 0.38], [3, 0.26], [4, 0.25], [4, 0.13]]:
				var toll: Node2D = load("res://game/toll.gd").new()
				guard.hp = 1000.0 * row[1]
				toll.form = row[0]
				toll.guard = guard
				_come_through(toll, hero, tempo, "toll in form %d at %.2f" % row)
	# After a throw: from the wall and past the band.
	var slope: GDScript = load("res://game/slope.gd")
	var left: float = slope.TURN - slope.THROW - slope.FLIGHT
	_check((slope.BAND + 1.0) / 70.0 + 0.2 < left / 1.24, "downhill: the wall can be left in time")
	guard.free()
	hero.queue_free()


## Backwards from the end: which places are alive at each moment, for someone who can walk between them.
func _come_through(rule: Node2D, hero: Node2D, tempo: float, name: String) -> void:
	rule.begin(hero)
	if rule.get("_aims") != null and rule.form == 4:
		# The throws are aimed: whoever stands where they are must get away from each.
		rule._aims.fill(hero.position.x)
	const CELL := 7.0
	var beat := CELL / 70.0
	var wide := int(440 / CELL)
	var high := int(248 / CELL)
	var alive := PackedByteArray()
	alive.resize(wide * high)
	alive.fill(1)
	var steps := int(rule.length() / tempo / beat)
	for n in range(steps, -1, -1):
		var next := alive.duplicate()
		var deadly := range(4).map(func(i: int) -> float: return (n * beat + i * beat / 4.0) * tempo)
		for y in high:
			for x in wide:
				var spot := Vector2(20 + x * CELL, 20 + y * CELL)
				var lives := 0
				if not deadly.any(func(at: float) -> bool: return rule.hurts(spot, at)):
					for way: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						var to := Vector2i(x, y) + way
						if to.x >= 0 and to.y >= 0 and to.x < wide and to.y < high and alive[to.y * wide + to.x]:
							lives = 1
							break
				next[y * wide + x] = lives
		alive = next
		# Nobody moves in the first third of a second.
		if n * beat <= 0.35:
			break
	if rule.get("form") == 4:
		var cell := Vector2i((hero.position - Vector2(20, 20)) / CELL)
		_check(alive[cell.y * wide + cell.x] == 1, "%s cannot be come through from %s at %.2f" % [name, hero.position, tempo])
	else:
		# The way through the bar opens on the side the hero is on.
		var lost := range(alive.size()).filter(func(i: int) -> bool:
			return alive[i] == 0 and (rule.get("form") == null or (i % wide * CELL + 20 < 240) == (hero.position.x < 240)))
		_check(lost.is_empty(), "%s cannot be come through from %d places (%s, %.2f)" % [name, lost.size(), hero.position, tempo])
	rule.free()


## What a place seen from the side asks of the run.
class Stage extends Node:
	var who: Node2D

	func hero() -> Node2D:
		return who


## The pieces of the HUD can always be ridden to the end and the fall can be come through, by someone
## who looks a second ahead: whatever way chance has laid out, without the spikes.
func _places_can_be_kept() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	stage.who = load("res://game/hero.gd").new()
	root.add_child(stage.who)
	stage.who.setup("priest")
	for n in 5:
		seed(100 + n)
		var falls := n > 2
		var world: Node2D = load("res://game/%s.gd" % ("fall_world" if falls else "side_world")).new()
		world.run = stage
		world.fresh = n % 2 == 0
		root.add_child(world)
		world.begin()
		var hits := 0
		var spiked := 0
		var frames := 0
		while frames < 40 * 60 and world.step(1.0 / 60):
			frames += 1
			stage.who._shield_left = 0.0
			if stage.who.hp < stage.who.max_hp:
				stage.who.hp = stage.who.max_hp
				hits += 1
				spiked += int(not falls and not world._flung.is_empty())
			if falls:
				world.stick = Rider.fall(world)
			elif frames % Rider.HOLD == 0:
				var what: Array = Rider.choose(world)
				world.stick = Vector2(what[0], 0)
				if what[1]:
					world.jump()
		_check(world.done and world.time < 32.0, "place %d ends (%.1f s)" % [n, world.time])
		_check(spiked == 0 and hits <= 1, "place %d can be come through: %d blows, %d times on the spikes" % [n, hits, spiked])
		world.free()
	stage.who.queue_free()
	stage.queue_free()
	randomize()


func _first_meeting() -> void:
	var run := _to_heart()
	_check(run.stage == 3 and run.finale != null, "the guard waits past the last floor")
	_check(not run._map.visible, "no map there")
	run.checkpoint()
	run.second_life = true
	run.finale._world.done = true
	await _until(func() -> bool: return run.finale._aloof, 3, "he waits")
	var untouched: float = run.finale.guard.hp
	run.finale.guard.hit(500.0, Vector2.ZERO)
	run._hero.position = run.finale.guard.position + Vector2(0, 30)
	await _frames(40)
	_check(run.finale.guard.hp == untouched and run._hero.position.distance_to(run.finale.guard.position) > 40, "nothing touches him")
	await _until(func() -> bool: return _app.current() == "RunDefeat", 20, "burnt")
	_check(not run.finale.unveiled, "there was no fight without the gift")
	_check(run.finale.burning and _app._revived, "nothing is offered to the burnt")
	_check(int(_save.data.get("wins", 0)) == 0, "no victory yet")
	_check(_finale.seraph_waits(), "the seraph has a reason to come")
	_app.open_menu()
	_app.abandon_saved()


func _gift() -> void:
	_app.open_lobby()
	await _until(func() -> bool: return _app.lobby._bar.talking(), 5, "the seraph speaks")
	while _app.lobby._bar.talking():
		_app.lobby._bar._turn()
	await _frames(5)
	_check(_finale.gifted() and not _finale.seraph_waits(), "the gift is given once")
	await _frames(200)


func _fight() -> void:
	var run := _to_heart()
	var hero: Node2D = run._hero
	# The run is written here, and goes on from here.
	run.checkpoint()
	_app.open_menu()
	_app.act("@continue")
	run = _app.run
	hero = run._hero
	_check(run.stage == 3 and run.finale != null and run.stats()["room"] == "heart", "goes on in the same place")
	_kept = true
	var final: Node = run.finale
	final._world.done = true
	var guard: Node2D = final.guard
	await _until(func() -> bool: return not guard.staged, 35, "the fight begins")
	_check(_finale.seen("blow"), "after the blow of the scenes")
	_check(final.bar_share() == 1.0, "his bar is full")
	_check(hero.is_alive() and hero.hp == hero.max_hp, "the gift holds the first blow and heals")
	var before: float = guard.hp
	guard.hit(50.0, Vector2.ZERO)
	_check(guard.hp < before, "he can be hurt")
	await _turns(final, guard, run)
	guard.halt()
	guard._budget = INF
	guard.hit(1000000.0, Vector2.ZERO)
	_check(guard.hp >= guard.floor_hp, "but not past the next scene")
	await _until(func() -> bool: return guard.phase == 2 and not guard.staged, 8, "the second form")
	guard.hp = guard.max_hp * 0.6
	await _until(func() -> bool: return final._squeeze > 0 and not guard.staged, 6, "his small place")
	hero.position = Vector2(40, 40)
	final._squeeze = 15.0
	await _frames(3)
	_check(guard.away and guard.bodiless, "where he has no body")
	_check(final.HOLES[final._hole()].has_point(hero.position), "the bones push inwards")
	await _until(func() -> bool: return final._squeeze < 0 and not guard.staged, 8, "out of it")
	# Time runs back: the hero is where they were.
	for i in 170:
		final._trace.append([Vector2(100, 200), hero.hp, guard.hp, false])
	final._trace = final._trace.slice(-150)
	hero.position = Vector2(300, 200)
	guard.halt()
	final._begin_rewind()
	await _until(func() -> bool: return final._rewinding < 0, 2, "rewound")
	_check(hero.position.distance_to(Vector2(100, 200)) < 12 and final._echo_time >= 0, "back where it was, with a shade to run ahead")
	guard.hp = guard.floor_hp
	await _until(func() -> bool: return guard.phase == 3 and not guard.staged, 8, "the third form")
	guard.hp = guard.max_hp * 0.35
	await _until(func() -> bool: return final._world is Node2D and final.hud == "broken", 8, "the screen breaks")
	_check(run._controls.hub, "one button there")
	await _until(func() -> bool:
		final.jump()
		return final._world and final._world.has_method("belt_y"), 45, "the ruins of the HUD end in a fall")
	await _until(func() -> bool: return final._world == null and not guard.staged, 40, "and the fall in the hall")
	_check(final.hud == "" and not run._controls.hub and not final.hides_hud, "the HUD is whole again")
	_check(hero.visible and final._passage == null, "nothing is left of the ways between the places")
	guard.hp = guard.floor_hp
	await _frames(2)
	_check(final.bar_share() < 0.01, "his bar is empty")
	var saved: Dictionary = load("res://game/run_save.gd").read()
	var purse := [int(_save.data.get("wins", 0)), int(_save.data["essence"]), int(_save.data["runs"]), run.essence, run.bosses_slain]
	await _until(func() -> bool: return _app.current() == "RunVictory", 8, "the screen of a victory")
	_check(_app.feigned != null and guard.staged, "which is none")
	# Nothing on it leads anywhere: not the way back, not a phone call, not the button.
	_app._go_back()
	_app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(_app.current() == "RunVictory" and _app.feigned.wrong < 0, "it stands")
	_app.act("RunStats")
	_check(_app.current() == "RunVictory" and _app.feigned.wrong >= 0, "Continue only wakes him")
	await _until(func() -> bool: return _app.feigned == null, 12, "he climbs out")
	_check(_app.current() == "" and run.process_mode != Node.PROCESS_MODE_DISABLED and _app.result.is_empty(), "the run goes on")
	_check([int(_save.data.get("wins", 0)), int(_save.data["essence"]), int(_save.data["runs"]), run.essence, run.bosses_slain] == purse, "nothing was counted or paid")
	var after: Dictionary = load("res://game/run_save.gd").read()
	_check(not after.has("result") and after.get("run_id", "") == saved.get("run_id", "-"), "the saved run is still a run")
	await _until(func() -> bool: return guard.phase == 4 and not guard.staged, 12, "the last form")
	_check(final.bar_share() > 0.95, "his bar is full again")
	_check(not run._room.pits.is_empty() and not run._room.pit(hero.position), "the floor has holes, the hero is not in one")
	await _frames(400)
	# No blow may be under way that runs time, and his health, back.
	final.clear()
	guard.halt()
	final._rewinding = -1.0
	guard.hp = guard.floor_hp
	await _until(func() -> bool: return is_instance_valid(final._man), 30, "someone small is left of him")
	_check(not guard.visible, "and nothing of the monster")
	await _until(func() -> bool: return _app.current() == "RunVictory", 110, "the victory")
	_check(_app.feigned == null, "a true one")
	if _app.current() != "RunVictory":
		print("  as it stood: ", [_app.current(), hero.is_alive(), hero.hp, guard.turn, guard.hp, guard.staged, guard.held, final._beats.size(), final._spliced, final._rewinding])
	_app.act("RunStats")
	_check(int(_save.data["wins"]) == 1 and int(_finale.memory()["won"]) == 1, "counted once")
	_app.open_menu()


func _defeat() -> void:
	_kept = true
	var run := _to_heart()
	var final: Node = run.finale
	final._world.done = true
	await _until(func() -> bool: return not final.guard.staged, 20, "again")
	_kept = false
	final._walked = [Vector2(100, 100), Vector2(200, 200)]
	run._hero.hp = 0.0
	run._hero._fall_if_spent()
	await _until(func() -> bool: return _app.current() == "RunDefeat", 5, "fallen")
	_check(_finale.memory()["fell"] == 1 and _finale.memory()["spots"].size() == 2, "he remembers")
	_app._revive()
	await _frames(30)
	_check(run._hero.is_alive() and final.guard.hp > 0 and _app.current() == "", "up again, and it goes on")
	# A true run alone leads here.
	run.mode = "daily"
	run.stage = 2
	run.floor_number = 5
	_check(not run.leads_to_heart(), "the run of the day ends before him")
	_app.open_menu()
	_app.abandon_saved()
