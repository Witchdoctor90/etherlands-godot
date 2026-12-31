extends "res://game/flat_world.gd"
## The second place: a fall through nothing, towards an eye as large as the sky. What bites has a
## pink edge; dark things without one only fly past.

const PACE := 175.0
const LENGTH := 24.0
## Half the width and height that hurt, by sprite; and how fast it comes.
const PIECES := {"fall-block-0": [Vector2(8, 8), 190.0], "fall-block-1": [Vector2(13, 13), 170.0], "fall-block-2": [Vector2(21, 21), 145.0],
	"fall-column": [Vector2(28, 16), 160.0], "fall-bar": [Vector2(31, 12), 165.0], "fall-card": [Vector2(25, 29), 150.0], "fall-sword": [Vector2(9, 30), 215.0]}

## Things on their way up: [sprite, place, age].
var _things: Array = []
## Drawn strips of danger: [kind, age, x].
var _blows: Array = []
var _belt: Array = []
var _next := 1.4
var _count := 0
var _speed := Vector2.ZERO
var _hit := -9.0
var _decor: Array = []
var _look := 1.0


func begin() -> void:
	hero_at = Vector2(240, 110)
	for i in 6:
		_decor.append(["bg-fall-worlds-%d" % i, Vector2(randf_range(-40, 520), i * 95.0), randf_range(14, 26)])
		_decor.append(["bg-fall-relics-%d" % i, Vector2(randf_range(0, 480), i * 70.0 + 30.0), randf_range(46, 80)])
	pose("fall")


func _live(delta: float) -> void:
	_speed = _speed.lerp(Vector2(stick.x * PACE, stick.y * PACE * 0.6), 1.0 - exp(-delta * 9.0))
	hero_at += _speed * delta
	hero_at = hero_at.clamp(Vector2(20, 60), Vector2(460, 178))
	if absf(stick.x) > 0.25:
		facing = signf(stick.x)
	if time - _hit < 0.4:
		pose("fall-hit")
	elif absf(_speed.x) > 60:
		pose("fall-lean")
	else:
		pose("fall")
	_look = move_toward(_look, clampf((hero_at.x - 240.0) / 120.0, -1.0, 1.0) + 1.0, delta * 3.0)
	for thing: Array in _decor:
		thing[1].y -= thing[2] * delta
		if thing[1].y < -90:
			thing[1] = Vector2(randf_range(-40, 520), 360)
	_spawn(delta)
	_step_things(delta)
	_step_belt(delta)
	if time >= LENGTH:
		done = true


## The middle of the body.
func _body() -> Vector2:
	return hero_at + Vector2(0, -28)


func _struck(share: float) -> void:
	if hurt(share):
		_hit = time


func _spawn(delta: float) -> void:
	_next -= delta
	if _next > 0 or time > LENGTH - 2.2 or not _belt.is_empty():
		return
	_count += 1
	var haste := 1.0 - 0.3 * time / LENGTH
	match _count % 7:
		1, 3, 5:
			# A row of wreckage with one way through, never far from the hero.
			var lanes := 8
			var gap := clampi(int(hero_at.x / 60.0) + randi_range(-2, 2), 0, lanes - 1)
			for i in lanes:
				if absi(i - gap) <= 1 or randf() < 0.18:
					continue
				var kinds := ["fall-block-0", "fall-block-1", "fall-block-2", "fall-column", "fall-bar"]
				_things.append([kinds[randi() % kinds.size()], Vector2(30.0 + i * 60.0 + randf_range(-6, 6), 320.0 + randf_range(0, 46)), 0.0])
			_next = 1.5 * haste
		2:
			for i in 5:
				_blows.append(["feather", -0.22 * i, clampf(hero_at.x + (i - 2) * 46.0 + (_speed.x * 0.4), 16.0, 464.0)])
			_next = 1.7 * haste
		4:
			_blows.append(["gaze", 0.0, clampf(hero_at.x, 90.0, 390.0)])
			_next = 1.9 * haste
		6:
			_things.append(["fall-sword", Vector2(hero_at.x, 340.0), 0.0])
			_things.append(["fall-card", Vector2(fposmod(hero_at.x + 170.0, 480.0), 360.0), 0.0])
			_next = 0.9 * haste
		0:
			_belt = ["stop" if randf() < 0.5 else "run", -0.9, 0]
			_next = 0.8


func _step_things(delta: float) -> void:
	for thing: Array in _things.duplicate():
		thing[2] += delta
		var row: Array = PIECES[thing[0]]
		thing[1].y -= row[1] * (1.0 + 0.35 * time / LENGTH) * delta
		var off: Vector2 = (thing[1] - _body()).abs()
		if off.x < row[0].x + 6 and off.y < row[0].y + 10:
			_struck(0.75)
		if thing[1].y < -80:
			_things.erase(thing)
	for blow: Array in _blows.duplicate():
		blow[1] += delta
		var age: float = blow[1]
		if blow[0] == "feather":
			if age > 0.75:
				var y := feather_y(age)
				if absf(blow[2] - _body().x) < 11 and absf(y - _body().y) < 34:
					_struck(0.7)
				if y < -90:
					_blows.erase(blow)
		else:
			if age > 1.05 and age < 1.45 and absf(blow[2] - _body().x) < 72:
				_struck(0.9)
			if age > 1.8:
				_blows.erase(blow)


func feather_y(age: float) -> float:
	return 300.0 - (age - 0.75) * 520.0


func belt_y() -> float:
	return 330.0 - maxf(_belt[1], 0.0) * 210.0


func _step_belt(delta: float) -> void:
	if _belt.is_empty():
		return
	_belt[1] += delta
	if _belt[1] < 0:
		return
	var y := belt_y()
	if _belt[2] == 0 and y < _body().y + 6:
		var right: bool = (stick.length() > 0.25) == (_belt[0] == "run")
		_belt[2] = 1 if right else 2
		Sound.play("block" if right else "hit")
		if not right:
			_struck(0.9)
	if y < -70:
		_belt = []


func _draw() -> void:
	tile("bg-fall-space", 0, 0.0, Color.WHITE, -fposmod(time * 18.0, 270.0))
	tile("bg-fall-space", 0, 0.0, Color.WHITE, 270.0 - fposmod(time * 18.0, 270.0))
	for thing: Array in _decor:
		frame_of(thing[0], 0, thing[1], Color(0.62, 0.58, 0.75))
	var grown := 1.0 + 0.25 * time / LENGTH
	var eye := Vector2(240, HEIGHT - 70.0 * grown + 46.0 - 26.0 * time / LENGTH)
	if fmod(time, 5.0) < 0.5:
		frame_of("fall-eye-blink", mini(int(fmod(time, 5.0) * 12.0), 5), eye, Color.WHITE, grown)
	elif absf(_look - 1.0) > 0.35:
		frame_of("fall-eye-look", 0 if _look < 1.0 else 2, eye, Color.WHITE, grown)
	else:
		frame_of("fall-eye-idle", now("fall-eye-idle", time), eye, Color.WHITE, grown)
	for blow: Array in _blows:
		_draw_blow(blow)
	for thing: Array in _things:
		frame_of(thing[0], now(thing[0], thing[2]), thing[1])
	draw_hero(1.25)
	_draw_belt()
	tile("fx-fall-lines", now("fx-fall-lines", time))


func _draw_blow(blow: Array) -> void:
	var age: float = blow[1]
	if age < 0:
		return
	if blow[0] == "feather":
		if age < 0.75:
			frame_of("fx-fall-warn", mini(int(age / 0.75 * 6.0), 5), Vector2(blow[2], 135))
			frame_of("fx-fall-feather-tell", mini(int(age / 0.75 * 4.0), 3), Vector2(blow[2], 236))
		else:
			frame_of("fx-fall-feather-fly", now("fx-fall-feather-fly", age), Vector2(blow[2], feather_y(age)))
	elif age < 1.05:
		frame_of("fx-fall-gaze-tell", mini(int(age / 1.05 * 6.0), 5), Vector2(blow[2], 135))
	elif age < 1.45:
		frame_of("fx-fall-gaze-hit", mini(int((age - 1.05) * 10.0), 3), Vector2(blow[2], 135))
	else:
		frame_of("fx-fall-gaze-out", mini(int((age - 1.45) * 12.0), 3), Vector2(blow[2], 135))


func _draw_belt() -> void:
	if _belt.is_empty():
		return
	var kind: String = _belt[0]
	if _belt[1] < 0:
		frame_of("ui-tell-" + kind, now("ui-tell-stop", time), Vector2(240, 236), Color.WHITE, 1.5, -PI / 2 if kind == "run" else 0.0)
		return
	var y := belt_y()
	var count := int(ceilf((WIDTH + spare * 2) / 96.0))
	for n in count:
		var at := Vector2(-spare + 48.0 + n * 96.0, y)
		if _belt[2] == 0:
			frame_of("fx-%s-belt" % kind, now("fx-%s-belt" % kind, time), at)
		else:
			var passed := (_body().y + 6 - y) / 210.0
			frame_of("fx-%s-belt-%s" % [kind, "pass" if _belt[2] == 1 else "fail"], mini(int(passed * 14.0), 5), at)
