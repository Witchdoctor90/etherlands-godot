extends RefCounted
## The casts of magic weapons that are not plain shots, rays, seals or chains (data/casts.csv).

const Reactions := preload("res://game/reactions.gd")
const Projectile := preload("res://game/projectile.gd")

const METEOR_DELAY := 0.8
const STRIKE_DELAY := 0.2
const SPIKES := 5
const DROPS := 10
const DROP_RADIUS := 18.0
const DROP_FALL := 0.14
const PULSE := 0.35
## How fast a tornado drags, and how close it brings them.
const PULL := 110.0
const EYE := 6.0
const ORBIT := 28.0
const ORBIT_SPEED := 4.5
const ORBIT_AGAIN := 0.4

## Things that happen later: [seconds left, what to call].
var _later: Array = []
## Pictures that wait for a later moment, so that a cleared room takes them along.
var _marks: Array = []
var _tornadoes: Array[Dictionary] = []
var _pulsars: Array[Dictionary] = []
## The one ring of satellites; empty when there is none.
var _orbit := {}


func clear() -> void:
	_later.clear()
	for node: Variant in _marks:
		_drop(node)
	_marks.clear()
	for thing: Dictionary in _tornadoes + _pulsars:
		_drop(thing["node"])
	_tornadoes.clear()
	_pulsars.clear()
	_end_orbit()


func cast(combat: RefCounted, hero: Node2D, weapon: Dictionary, damage: float, from: Vector2) -> void:
	var run: Node = combat.run
	var element: String = weapon["element"]
	var at: Vector2 = hero.target.position if hero.target else hero.position + hero.aim * 70
	var hit := {"damage": damage, "status": weapon["status"], "chance": weapon["chance"] * weapon["proc"], "element": element,
		"force": Reactions.force(weapon["knock"])}
	match weapon["cast"]:
		"meteor":
			var mark := _mark(run, element, at, weapon["blast"])
			var rock: AnimatedSprite2D = run.marker("fx-meteor-fall", at + Vector2(-50, -120))
			rock.offset = Vector2.ZERO
			rock.scale = Vector2(1.5, 1.5)
			Reactions.paint(rock, "fx-meteor-fall", element)
			rock.z_index = 6
			_marks.append(rock)
			rock.create_tween().tween_property(rock, "position", at, METEOR_DELAY).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			_after(METEOR_DELAY, func() -> void:
				_drop(mark)
				_drop(rock)
				Sound.play("explosion")
				run.feel.shake(0.2, 3.0)
				run.effect("fx-expl-48", at)
				run.effect("fx-smoke2", at)
				run._lay("dec-st-scorch", at)
				_area(combat, at, weapon["blast"], hit))
		"strike":
			var mark := _mark(run, element, at, weapon["blast"])
			_after(STRIKE_DELAY, func() -> void:
				_drop(mark)
				var sprite := "fx-strike-bolt" if element in ["fire", "storm", "earth", "plasma"] else "fx-strike-light"
				Reactions.paint(run.effect(sprite, at + Vector2(0, -44)), sprite, element)
				run.feel.shake(0.1, 2.0)
				_area(combat, at, weapon["blast"], hit))
		"spikes":
			for i in SPIKES:
				var point: Vector2 = hero.position + hero.aim * (22.0 + i * 20.0)
				# The line stops at a wall.
				if run._room.blocked(point):
					break
				_after(0.06 * i, func() -> void:
					Reactions.paint(run.effect("fx-spikes", point + Vector2(0, -12)), "fx-spikes", element)
					run.cover.hit(point, damage, hero.aim)
					_area(combat, point, weapon["blast"], hit, false))
		"wave":
			var half: float = deg_to_rad(weapon["spread"]) / 2
			var reach: float = weapon["reach"]
			var cone: AnimatedSprite2D = run.effect("fx-wave-cone", hero.position + Vector2(0, -6) + hero.aim * reach / 2)
			cone.rotation = hero.aim.angle()
			cone.scale = Vector2.ONE * reach / 64.0
			Reactions.paint(cone, "fx-wave-cone", element)
			for enemy: Node2D in run.enemies():
				var offset: Vector2 = enemy.position - hero.position
				if enemy.is_awake() and offset.length() <= reach + enemy.radius and absf(hero.aim.angle_to(offset)) <= half:
					_strike(combat, enemy, offset.normalized(), hit)
			run.cover.swing(hero.position, hero.aim, reach, half, damage)
			run.parry(hero.position, hero.aim, reach, half)
		"rain":
			var mark := _mark(run, element, at, weapon["blast"])
			for i in DROPS:
				var turn := i * 2.4
				# The first drop falls on the target; the rest spiral out over the patch.
				var point: Vector2 = at + Vector2.from_angle(turn) * (weapon["blast"] - 8.0) * sqrt(float(i) / DROPS)
				var lands: float = weapon["life"] * (i + 1) / DROPS
				_after(lands - DROP_FALL, func() -> void:
					var drop: AnimatedSprite2D = run.marker("fx-rain-drop", point + Vector2(0, -56))
					drop.offset = Vector2.ZERO
					Reactions.paint(drop, "fx-rain-drop", element)
					_marks.append(drop)
					drop.create_tween().tween_property(drop, "position", point, DROP_FALL))
				_after(lands, func() -> void:
					_marks = _marks.filter(func(old: Variant) -> bool:
						if is_instance_valid(old) and old.position.distance_to(point) < 1.0 and old.scale == Vector2.ONE:
							old.queue_free()
							return false
						return is_instance_valid(old))
					Reactions.paint(run.effect("fx-rain-splash", point), "fx-rain-splash", element)
					_area(combat, point, DROP_RADIUS, hit, false))
			_after(weapon["life"] + 0.1, func() -> void: _drop(mark))
		"ring":
			var centre: Vector2 = hero.position
			var wave: AnimatedSprite2D = run.effect("fx-ring-wave", centre + Vector2(0, -4))
			wave.scale = Vector2.ONE * weapon["blast"] * 2 / 96.0
			Reactions.paint(wave, "fx-ring-wave", element)
			_area(combat, centre, weapon["blast"], hit, false)
			run.parry(centre, hero.aim, weapon["blast"], PI)
		"burst":
			for i in int(weapon["pellets"]):
				_after(0.07 * i, func() -> void:
					if not is_instance_valid(hero) or not hero.is_alive():
						return
					Sound.play("magic")
					var shot := Projectile.new()
					shot.setup(Data.elements[element]["proj"], hero.aim.rotated(run.random.randf_range(-0.06, 0.06)), weapon["speed"], damage)
					shot.position = hero.position + Vector2(0, -6) + hero.aim * 10
					shot.life = weapon["life"]
					shot.status = weapon["status"]
					shot.chance = weapon["chance"]
					shot.proc = weapon["proc"]
					shot.element = element
					shot.force = hit["force"]
					run.add_shot(shot))
		"pulsar":
			var orb: AnimatedSprite2D = run.marker("fx-pulsar", from)
			orb.offset = Vector2.ZERO
			Reactions.paint(orb, "fx-pulsar", element)
			_pulsars.append({"node": orb, "velocity": hero.aim * float(weapon["speed"]), "left": float(weapon["life"]), "wait": 0.1,
				"radius": weapon["blast"], "hit": hit})
		"satellites":
			_end_orbit()
			var orbs: Array = []
			for i in int(weapon["pellets"]):
				var orb: AnimatedSprite2D = run.marker("fx-satellite", hero.position)
				orb.offset = Vector2.ZERO
				Reactions.paint(orb, "fx-satellite", element)
				orbs.append(orb)
			_orbit = {"hero": hero, "orbs": orbs, "left": float(weapon["life"]), "angle": hero.aim.angle(), "hit": hit, "wait": {}}
		"tornado":
			var node: AnimatedSprite2D = run.marker("fx-tornado", at)
			node.offset = Vector2(0, -24)
			node.scale = Vector2(1.5, 1.5)
			node.z_index = 4
			# Those caught in it stay in sight.
			node.modulate.a = 0.75
			_tornadoes.append({"node": node, "at": at, "radius": weapon["blast"], "left": float(weapon["life"]), "wait": 0.0,
				"hit": hit, "marked": {}})


func step(combat: RefCounted, delta: float) -> void:
	var run: Node = combat.run
	for entry: Array in _later.duplicate():
		if not _later.has(entry):
			continue
		entry[0] -= delta
		if entry[0] <= 0:
			_later.erase(entry)
			entry[1].call()
	for tornado: Dictionary in _tornadoes.duplicate():
		tornado["left"] -= delta
		tornado["wait"] -= delta
		var bites: bool = tornado["wait"] <= 0
		if bites:
			tornado["wait"] = 0.5
		for enemy: Node2D in run.enemies():
			var distance: float = enemy.position.distance_to(tornado["at"])
			if not enemy.is_awake() or distance > tornado["radius"] + enemy.radius:
				continue
			if not enemy.is_boss:
				enemy.pull = enemy.position.direction_to(tornado["at"]) * PULL if distance > EYE else Vector2(0.001, 0)
			if bites:
				# The wind marks each one once; later bites carry no element and set nothing off again.
				var element: String = "" if tornado["marked"].has(enemy.get_instance_id()) else "air"
				tornado["marked"][enemy.get_instance_id()] = true
				combat.strike(enemy, tornado["hit"]["damage"], Vector2.ZERO, "", 0.0, element)
		if tornado["left"] <= 0:
			_tornadoes.erase(tornado)
			_drop(tornado["node"])
	for pulsar: Dictionary in _pulsars.duplicate():
		pulsar["left"] -= delta
		pulsar["wait"] -= delta
		var node: AnimatedSprite2D = pulsar["node"]
		var next: Vector2 = node.position + pulsar["velocity"] * delta
		# A wall stops it where it is; it goes on pulsing.
		if not run._room.blocked(next + Vector2(0, 4)):
			node.position = next
		if pulsar["wait"] <= 0:
			pulsar["wait"] = PULSE
			var centre: Vector2 = node.position + Vector2(0, 6)
			run.effect(Data.elements[pulsar["hit"]["element"]]["nova"], node.position)
			_area(combat, centre, pulsar["radius"], pulsar["hit"], false)
		if pulsar["left"] <= 0:
			_pulsars.erase(pulsar)
			_drop(node)
	_step_orbit(combat, delta)


func _step_orbit(combat: RefCounted, delta: float) -> void:
	if _orbit.is_empty():
		return
	var hero: Node2D = _orbit["hero"]
	_orbit["left"] -= delta
	if _orbit["left"] <= 0 or not hero.is_alive():
		_end_orbit()
		return
	_orbit["angle"] += ORBIT_SPEED * delta
	var wait: Dictionary = _orbit["wait"]
	for id: int in wait:
		wait[id] -= delta
	var orbs: Array = _orbit["orbs"]
	for i in orbs.size():
		var orb: AnimatedSprite2D = orbs[i]
		orb.position = hero.position + Vector2(0, -6) + Vector2.from_angle(_orbit["angle"] + i * TAU / orbs.size()) * ORBIT
		for enemy: Node2D in combat.run.enemies():
			if enemy.is_awake() and wait.get(enemy.get_instance_id(), 0.0) <= 0 and orb.position.distance_to(enemy.position + Vector2(0, -enemy.radius)) <= enemy.radius + 7:
				wait[enemy.get_instance_id()] = ORBIT_AGAIN
				_strike(combat, enemy, hero.position.direction_to(enemy.position), _orbit["hit"])


func _end_orbit() -> void:
	for orb: Variant in _orbit.get("orbs", []):
		_drop(orb)
	_orbit = {}


func _after(seconds: float, what: Callable) -> void:
	_later.append([seconds, what])


func _strike(combat: RefCounted, enemy: Node2D, way: Vector2, hit: Dictionary) -> void:
	combat.strike(enemy, hit["damage"], way * hit["force"], hit["status"], hit["chance"], hit["element"])


## Everyone within a circle takes the hit and is thrown away from its middle.
func _area(combat: RefCounted, at: Vector2, radius: float, hit: Dictionary, show := true) -> void:
	if show:
		combat.run.effect(Data.elements[hit["element"]]["nova"], at + Vector2(0, -4))
	combat.run.cover.hit_area(at, radius, hit["damage"])
	for enemy: Node2D in combat.run.enemies():
		if enemy.is_awake() and at.distance_to(enemy.position) <= radius + enemy.radius:
			_strike(combat, enemy, at.direction_to(enemy.position), hit)


## The circle on the floor that shows where a late cast will land.
func _mark(run: Node, element: String, at: Vector2, radius: float) -> AnimatedSprite2D:
	var sprite: String = Data.elements[element]["glyph"]
	var node: AnimatedSprite2D = run.marker(sprite, at)
	node.offset = Vector2.ZERO
	node.scale = Vector2.ONE * radius * 2 / SpriteLibrary.entry(sprite)["width"]
	node.modulate.a = 0.8
	_marks = _marks.filter(func(old: Variant) -> bool: return is_instance_valid(old))
	_marks.append(node)
	return node


func _drop(node: Variant) -> void:
	if is_instance_valid(node):
		node.queue_free()
