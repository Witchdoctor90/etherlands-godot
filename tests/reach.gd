extends SceneTree
## godot --headless --fixed-fps 60 -s tests/reach.gd : every foe can be shot from every side, also by
## the wall and in the corner, and none can hide inside a wall. Otherwise a room never opens.

var _app: Node
var _frame := 0
var _errors := 0
var _cases := []
var _case := -1
var _spent := 0
var _foe: Node2D


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		root.get_node("SaveGame").data["intro_seen"] = true
		_app.act("@run")
		for id: String in root.get_node("Data").enemies:
			for at: Array in [[Vector2(200, 140), Vector2(44, 0)], [Vector2(24, 20), Vector2(36, 0)]]:
				_cases.append([id] + at)
	if _frame < 10:
		return false
	var run: Node = _app.run
	var hero: Node2D = run._hero
	hero.hp = hero.max_hp
	if _case < 0 or not is_instance_valid(_foe) or _foe.hp < 100000 or _spent > 90:
		if _case >= 0:
			_check(is_instance_valid(_foe) and _foe.hp < 100000, "a pistol hits %s from %s" % [_cases[_case][0], _cases[_case][1]])
			run._enemies.erase(_foe)
			_foe.queue_free()
		_case += 1
		_spent = 0
		if _case >= _cases.size():
			return _walls(run)
		hero.equip("gun-pistol")
		_foe = load("res://game/enemy.gd").new()
		_foe.setup(_cases[_case][0])
		_foe.hp = 100000
		run._add_enemy(_foe)
		_foe._spawn_left = 0.001
	hero.position = _cases[_case][1]
	hero._shot_left = minf(hero._shot_left, 0.1)
	_foe.position = _cases[_case][1] + _cases[_case][2]
	run._controls.held = true
	_spent += 1
	return false


func _walls(run: Node) -> bool:
	var foe: Node2D = load("res://game/enemy.gd").new()
	foe.setup("cave-bat")
	run._add_enemy(foe)
	foe._spawn_left = 0.0
	for spot: Vector2 in [Vector2(350, 5), Vector2(3, 140), Vector2(240, 268), Vector2(477, 30)]:
		foe.position = spot
		foe.step(1.0 / 60.0, run._hero)
		_check(run._room.inner().has_point(foe.position), "out of the wall: %s stays at %s" % [spot, foe.position])
	print("reach: cases=%d errors=%d" % [_cases.size(), _errors])
	quit(1 if _errors else 0)
	return true


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", message)
