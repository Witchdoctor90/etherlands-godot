extends "res://game/flat_world.gd"
## The first of the guard's places: the player's own HUD, broken, hanging over spikes. The hero
## jumps over the pieces while the guard strikes through the glass from the other side.

const GRAVITY := 660.0
const LEAP := 272.0
const PACE := 112.0
const LAST := 24.0
## Where the spikes begin to bite.
const PIT := 236.0
## Pieces: [kind, left, top, wide]. A bar is made of 32 wide lengths with an end on each side.
const PIECES: Array = [["hp", 96.0, 176.0, 160.0], ["mp", 292.0, 146.0, 128.0], ["skill", 30.0, 142.0, 48.0], ["attack", 372.0, 206.0, 66.0], ["mp", 176.0, 104.0, 96.0]]
const CRACK := 0.75
const BACK := 2.6
## Heights of the arms: what the hero has to jump over or stand under.
const HAND := Vector2(58, 44)

## "whole", "crack", "break", "gone" for each piece, and since when.
var states: Array = []
var _speed := 0.0
var _ground := 0.0
var _wish := 0.0
var _landed := 0.0
var _on := -1
## What is coming: [kind, age, place, struck].
var _blows: Array = []
var _next := 2.2
var _count := 0
var _guard_hit := -9.0
var _ending := -1.0
var _curtain: Array = []


func begin() -> void:
	for piece: Array in PIECES:
		states.append(["whole", 0.0])
	hero_at = Vector2(150, 176)
	pose("side-idle")


func jump() -> void:
	_wish = 0.13


func top_of(i: int) -> float:
	return PIECES[i][2] + sin(time * 1.3 + i * 1.7) * 1.5


## The piece under the feet, -1 for none.
func under(x: float, y: float, reach := 3.0) -> int:
	if _ending >= 0:
		return -1
	for i in PIECES.size():
		if states[i][0] in ["break", "gone"]:
			continue
		if x > PIECES[i][1] - 3 and x < PIECES[i][1] + PIECES[i][3] + 3 and absf(y - top_of(i)) <= reach:
			return i
	return -1


func _last_piece(x: float, y: float, reach: float) -> bool:
	return _ending >= 0 and _ending < 3.6 and x > 192 and x < 288 and absf(y - 166.0) <= reach


func _live(delta: float) -> void:
	_wish -= delta
	_ground -= delta
	_landed -= delta
	for i in states.size():
		states[i][1] += delta
		match states[i][0]:
			"crack":
				if states[i][1] > CRACK:
					states[i] = ["break", 0.0]
					Sound.play("rockfall")
			"break":
				if states[i][1] > 0.6:
					states[i] = ["gone", 0.0]
			"gone":
				if states[i][1] > BACK and time < LAST:
					states[i] = ["whole", 0.0]
	_move(delta)
	_attack(delta)
	if time >= LAST and _ending < 0 and _blows.is_empty() and _curtain.is_empty():
		_ending = 0.0
		for i in states.size():
			if states[i][0] != "gone":
				states[i] = ["break", 0.0]
		Sound.play("explosion")
		_shake = 0.4
		# Whoever was standing somewhere is given the way to the last piece.
		_speed = -LEAP * 0.9
	if _ending >= 0:
		_ending += delta
		if _ending > 4.4 or (_ending > 1.0 and hero_at.y > PIT):
			done = true


func _move(delta: float) -> void:
	var way := clampf(stick.x * 1.4, -1.0, 1.0) if absf(stick.x) > 0.2 else 0.0
	hero_at.x = clampf(hero_at.x + way * PACE * delta, 6.0 - minf(spare, 20.0), WIDTH - 6.0 + minf(spare, 20.0))
	if way != 0:
		facing = signf(way)
	var before := hero_at.y
	_speed = minf(_speed + GRAVITY * delta, 420.0)
	hero_at.y += _speed * delta
	_on = -1
	if _speed >= 0:
		for i in PIECES.size():
			var top := top_of(i)
			if under(hero_at.x, top) == i and before <= top + 3.0 and hero_at.y >= top - 1.0:
				_on = i
				hero_at.y = top
		if _last_piece(hero_at.x, 166.0, 1.0) and before <= 169.0 and hero_at.y >= 165.0:
			hero_at.y = 166.0
			_on = 99
	if _on >= 0:
		if _ground <= 0 and _speed > 60:
			_landed = 0.25
			Sound.play("land")
			pose("land")
		_speed = 0.0
		_ground = 0.1
	if _ground > 0 and _wish > 0:
		_ground = 0.0
		_wish = 0.0
		_speed = -LEAP
		_landed = 0.0
		Sound.play("jump")
		pose("jump")
	elif _on >= 0:
		if way != 0:
			pose("side-run")
		elif _landed <= 0:
			pose("side-idle")
	elif _speed > 20:
		pose("air")
	if hero_at.y > PIT and _ending < 0:
		hurt(0.9)
		Sound.play("pain")
		_rescue()


## Back onto the nearest piece that is whole.
func _rescue() -> void:
	var best := -1
	for i in PIECES.size():
		if states[i][0] == "whole" and (best < 0 or absf(_centre(i) - hero_at.x) < absf(_centre(best) - hero_at.x)):
			best = i
	if best < 0:
		best = 0
		states[0] = ["whole", 0.0]
	hero_at = Vector2(_centre(best), top_of(best) - 30.0)
	_speed = 0.0


func _centre(i: int) -> float:
	return PIECES[i][1] + PIECES[i][3] / 2.0


func _attack(delta: float) -> void:
	_next -= delta
	if _next <= 0 and time < LAST - 1.6 and _curtain.is_empty():
		_count += 1
		match _count % 5:
			1, 3:
				# The hand comes down on whatever the hero stands on.
				var i := under(hero_at.x, hero_at.y, 60.0)
				if i < 0:
					i = randi() % PIECES.size()
				_blows.append(["hand", 0.0, Vector2(clampf(hero_at.x, PIECES[i][1] + 10, PIECES[i][1] + PIECES[i][3] - 10), top_of(i)), false, i])
				_guard_hit = time
				_next = 1.9
			2:
				var from_left := hero_at.x > 240
				for n in 2:
					_blows.append(["arm", -0.55 * n, Vector2(0.0 if from_left else 480.0, clampf(hero_at.y - 14.0 - n * 34.0, 60.0, 200.0)), false, 0])
				_next = 2.3
			4:
				for n in 4:
					_blows.append(["ray", -0.28 * n, Vector2(clampf(hero_at.x + (n - 1) * 62.0 * facing, 20.0, 460.0), 0.0), false, 0])
				_next = 2.6
			0:
				var kind := "stop" if _count % 10 == 0 else "run"
				var way := 1.0 if hero_at.x > 240 else -1.0
				_curtain = [kind, way, -1.0, 0]
				_next = 1.2
		if time > LAST * 0.5:
			_next *= 0.78
	for blow: Array in _blows.duplicate():
		blow[1] += delta
		if not _hits(blow):
			_blows.erase(blow)
	_step_curtain(delta)


## False once the blow is over.
func _hits(blow: Array) -> bool:
	var age: float = blow[1]
	var at: Vector2 = blow[2]
	match blow[0]:
		"hand":
			if age > 0.95 and not blow[3]:
				blow[3] = true
				Sound.play("explosion")
				_shake = 0.25
				if states[blow[4]][0] == "whole":
					states[blow[4]] = ["crack", 0.0]
			if age > 0.95 and age < 1.25 and absf(hero_at.x - at.x) < HAND.x and hero_at.y > at.y - HAND.y and hero_at.y < at.y + 22:
				hurt(0.9)
			return age < 1.9
		"arm":
			if age > 0.8 and age < 1.25 and absf(hero_at.x - at.x) < 188 and hero_at.y > at.y - 10 and hero_at.y - 30 < at.y + 10:
				hurt(0.8)
			return age < 1.7
		"ray":
			if age > 0.85 and age < 1.15 and absf(hero_at.x - at.x) < 15:
				hurt(0.8)
			return age < 1.3
	return false


## A curtain crosses the whole place: eyes let through whoever stands still, arrows whoever moves.
func _step_curtain(delta: float) -> void:
	if _curtain.is_empty():
		return
	_curtain[2] += delta
	if _curtain[2] < 0:
		return
	var x := curtain_x()
	if _curtain[3] == 0 and absf(x - hero_at.x) < 6:
		var moving := absf(stick.x) > 0.2 or _on < 0
		var right: bool = moving == (_curtain[0] == "run")
		_curtain[3] = 1 if right else 2
		Sound.play("block" if right else "hit")
		if not right:
			hurt(0.9)
	if x < -80 or x > 560:
		_curtain = []


func curtain_x() -> float:
	return 240.0 - _curtain[1] * 300.0 + _curtain[1] * maxf(_curtain[2], 0.0) * 230.0


func _draw() -> void:
	tile("bg-ui-void", 0, time * 4.0)
	var hit := time - _guard_hit
	if hit < 1.0:
		frame_of("bg-ui-guard-hit", mini(int(hit * 10.0), 9), Vector2(240, 135))
	else:
		frame_of("bg-ui-guard-idle", now("bg-ui-guard-idle", time), Vector2(240, 135))
	frame_of("bg-ui-cracks", clampi(int(time / LAST * 3.0), 0, 2), Vector2(240, 135))
	tile("bg-ui-debris-near", now("bg-ui-debris-near", time), -time * 6.0)
	for i in PIECES.size():
		_draw_piece(i)
	if _ending >= 0:
		frame_of("plat-last", clampi(int(_ending / 4.0 * 14.0), 0, 13), Vector2(240, 200))
	tile("room-ui-spikes", now("room-ui-spikes", time), 0.0, Color.WHITE, HEIGHT - 42.0)
	draw_hero()
	if _landed > 0:
		frame_of("fx-plat-dust", mini(int((0.25 - _landed) * 24.0), 5), hero_at + Vector2(0, -10))
	for blow: Array in _blows:
		_draw_blow(blow)
	_draw_curtain()


func _draw_piece(i: int) -> void:
	var piece: Array = PIECES[i]
	var state: String = states[i][0]
	var age: float = states[i][1]
	if state == "gone":
		# Its shade shows a moment before it is back.
		if age < BACK - 0.7:
			return
	var tint := Color(1, 1, 1, 0.3) if state == "gone" else Color(1.6, 1.6, 1.6) if state == "whole" and age < 0.12 and time > 1 else Color.WHITE
	var top := top_of(i)
	if piece[0] in ["hp", "mp"]:
		var count := int(piece[3] / 32.0)
		for n in count:
			var part: String = "plat-%s-%s" % [piece[0], "left" if n == 0 else "right" if n == count - 1 else "mid"]
			_draw_part(part, state, age, Vector2(piece[1] + 16 + n * 32, top + 9.5), tint)
	else:
		var half: float = {"attack": 32.5, "skill": 23.0}[piece[0]]
		_draw_part("plat-" + piece[0], state, age, Vector2(piece[1] + piece[3] / 2.0, top + half), tint)


func _draw_part(sprite: String, state: String, age: float, at: Vector2, tint: Color) -> void:
	match state:
		"crack":
			frame_of(sprite + "-crack", mini(int(age / CRACK * 6.0), 5), at + (Vector2(randf_range(-1, 1), 0)))
		"break":
			frame_of(sprite + "-break", mini(int(age / 0.6 * 8.0), 7), at + Vector2(0, 7))
		_:
			frame_of(sprite, 0, at, tint)


func _draw_blow(blow: Array) -> void:
	var age: float = blow[1]
	var at: Vector2 = blow[2]
	if age < 0:
		return
	match blow[0]:
		"hand":
			var middle := at + Vector2(0, -36)
			if age < 0.95:
				frame_of("fx-ui-hand-tell", mini(int(age / 0.95 * 4.0), 3), middle)
			elif age < 1.2:
				frame_of("fx-ui-hand-hit", mini(int((age - 0.95) * 12.0), 2), middle)
			elif age < 1.5:
				frame_of("fx-ui-hand-hold", int((age - 1.2) * 8.0) % 4, middle)
			else:
				frame_of("fx-ui-hand-out", mini(int((age - 1.5) * 10.0), 3), middle)
		"arm":
			var frame := int(age / 0.8 * 4.0) if age < 0.8 else mini(4 + int((age - 0.8) * 9.0), 9)
			var mirror := at.x > 240
			var large := 1.55
			frame_of("fx-hands-wall", frame, at + Vector2((-1.0 if mirror else 1.0) * 72.0 * large, 0), Color.WHITE, large, 0.0, mirror)
		"ray":
			var frame := int(age / 0.85 * 3.0) if age < 0.85 else mini(3 + int((age - 0.85) * 12.0), 7)
			for n in 2:
				frame_of("fx-pillar", frame, Vector2(at.x, 208.0 - 68.0 - n * 126.0) if n == 0 or frame > 2 else Vector2(-900, 0))


func _draw_curtain() -> void:
	if _curtain.is_empty():
		return
	var kind: String = _curtain[0]
	var way: float = _curtain[1]
	if _curtain[2] < 0:
		var edge := (28.0 - spare * 0.7) if way > 0 else (WIDTH - 28.0 + spare * 0.7)
		frame_of("ui-tell-" + kind, now("ui-tell-stop", time), Vector2(edge, 130), Color.WHITE, 1.5, 0.0, way < 0)
		return
	var x := curtain_x()
	for n in 3:
		var at := Vector2(x, 48.0 + n * 96.0)
		var sprite: String = "fx-%s-wall" % kind
		if _curtain[3] > 0:
			var passed := absf(x - hero_at.x) / 230.0
			sprite = "fx-%s-%s" % [kind, "pass" if _curtain[3] == 1 else "fail"]
			frame_of(sprite, mini(int(passed * 14.0), 5), at, Color.WHITE, 1.0, 0.0, way < 0)
		else:
			frame_of(sprite, now(sprite, time), at, Color.WHITE, 1.0, 0.0, way < 0)
