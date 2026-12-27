extends SceneTree
## godot --headless --fixed-fps 60 -s tests/foes.gd : what the bodies of foes show, and that they fall and stay.

var _app: Node
var _frame := 0
var _errors := 0
var _foes := {}
var _shown := {}


func _initialize() -> void:
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	var run: Node = _app.run
	if _frame == 3:
		root.get_node("SaveGame").data["intro_seen"] = true
		_app.act("@lobby")
		_app.open_menu()
		_app.act("@run")
	elif _frame == 30:
		var script: GDScript = load("res://game/enemy.gd")
		var spot := 0
		for id: String in ["goblin", "wolf", "skel-archer", "ogre", "bat", "mage-idle"]:
			var foe: Node2D = script.new()
			foe.setup(id)
			run._add_enemy(foe)
			foe.position = run.hero().position + Vector2.from_angle(TAU * spot / 6.0) * 60.0
			foe.hp = 1000.0
			foe._spawn_left = 0.01
			_foes[id] = foe
			_shown[id] = {}
			spot += 1
			_check(foe.top > foe.chest and foe.chest >= foe.radius, "%s stands: top %s, chest %s" % [id, foe.top, foe.chest])
		_check(_foes["bat"]._aloft and not _foes["goblin"]._aloft, "only fliers cast a shadow")
	elif _frame > 30 and _frame < 700:
		run.hero().hp = run.hero().max_hp
		for id: String in _foes:
			var sprite: AnimatedSprite2D = _foes[id]._sprite
			_shown[id][String(sprite.animation)] = true
			if sprite.flip_h:
				continue
			var reach: float = _foes[id].muzzle().x - _foes[id].position.x
			_check(reach >= 0.0, "%s shoots from the side it looks to: %s" % [id, reach])
	elif _frame == 700:
		for id: String in _foes:
			for animation in ["move", "attack"] + ([] if id == "goblin" else ["windup"]):
				_check(_shown[id].has(animation), "%s shows its %s" % [id, animation])
			_foes[id].hit(5000.0, Vector2.ZERO)
	elif _frame == 800:
		var bodies: Array = run._floor_layer.get_children().filter(func(node: Node) -> bool: return node is AnimatedSprite2D)
		_check(bodies.size() == _foes.size(), "bodies stay: %d of %d" % [bodies.size(), _foes.size()])
		print("foes: errors=%d" % _errors)
		quit(1 if _errors > 0 else 0)
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)
