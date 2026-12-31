extends "res://game/flat_world.gd"
## The second place: a fall towards an eye as large as the sky, which opens, follows with its gaze
## and in the end is what one falls into. Calm, storm, a breath held over a slab of the hall, the
## slab bursts, and a dive. What bites has a pink edge; dark things without one only fly past.

## How far the stick gets the hero, once the weight has given way.
const PACE := 205.0
const HEAVY := 4.6
const LARGE := 1.5
const LENGTH := 17.8
## When the parts begin: the eye opens, storm, the breath, the slab bursts, into the eye.
const OPENS := 3.4
const STORM := 4.6
const BREATH := 9.4
const BURST := 10.9
const SWALLOW := 16.2
## Half the width and height that hurt, by sprite; and how fast it comes.
const PIECES := {"fall-block-0": [Vector2(8, 8), 200.0], "fall-block-1": [Vector2(13, 13), 180.0], "fall-block-2": [Vector2(21, 21), 155.0],
	"fall-column": [Vector2(28, 16), 170.0], "fall-bar": [Vector2(31, 12), 175.0], "fall-card": [Vector2(25, 29), 160.0], "fall-sword": [Vector2(9, 30), 225.0]}
## What comes up out of the deep towards the eye of the player: seconds until it is level with the hero.
const RUSH := 1.45
const RUSH_SIZE := Vector2(40, 38)
## When what comes; between the parts there is air.
const PLAN: Array = [[1.0, "few"], [2.1, "rush"], [4.0, "gaze"], [5.4, "row"], [6.3, "rush"], [7.2, "feathers"],
	[11.5, "row"], [12.2, "rush"], [13.4, "swords"], [14.3, "gaze"], [14.6, "rush"]]
## The part of the picture of the hall that he falls through.
const SLAB := Rect2(20, 206, 440, 48)
const CLOTH := [Color("3a0a18"), Color("a8203a"), Color("e0405a")]
const PINK := [Color("ff5cb8"), Color("ffd0ec"), Color("8a4ad0")]
const STONE := [Color("4a5478"), Color("6a78a0"), Color("2a2f4a"), Color("e84ca8")]

## Things on their way up: [sprite, place, age, passed].
var _things: Array = []
## Big ones out of the deep: [sprite, place, age, passed].
var _rushes: Array = []
## Drawn strips of danger: [kind, age, x].
var _blows: Array = []
var _belt: Array = []
var _plan := 0
var _speed := Vector2.ZERO
var _hit := -9.0
var _spin := 0.0
var _decor: Array = []
var _look := 1.0
## How fast everything rushes past: 1 in the storm.
var _rush := 0.3
var _depth := 0.0
var _slab := false
var _cells: Array = []
var _burst := -1.0
var _cloth: PackedVector2Array = []
var _wind := 0.0
var _bolt: PackedVector2Array = []
var _bolt_left := 0.0


func begin() -> void:
	hero_at = Vector2(240, 40)
	_speed = Vector2(0, 150)
	for i in 6:
		_decor.append(["bg-fall-worlds-%d" % i, Vector2(randf_range(-40, 520), i * 95.0), randf_range(20, 34), 1.0])
		_decor.append(["bg-fall-relics-%d" % i, Vector2(randf_range(0, 480), i * 70.0 + 30.0), randf_range(70, 110), 1.0])
	# The nearest: black, large, gone in a moment.
	for i in 3:
		_decor.append(["bg-fall-worlds-%d" % (2 + i % 2), Vector2([-60, 540, -90][i], 400.0 + i * 310.0), 420.0, 2.2])
	for i in 8:
		_cloth.append(hero_at + Vector2(0, -34 - i * 6))
	pose("fall")


func _live(delta: float) -> void:
	_wind -= delta
	if _wind <= 0:
		_wind = 2.4
		Sound.play("voidwind")
	var wanted := 0.62 + time * 0.06
	if time > STORM:
		wanted = 1.05
	if time > BREATH:
		wanted = 0.16
	if time > BURST - 0.55:
		wanted = 2.1
	if time > BURST:
		wanted = 1.5 + (time - BURST) * 0.05
	if time > SWALLOW:
		wanted = 2.4
	_rush = lerpf(_rush, wanted, 1.0 - exp(-delta * (5.0 if time > BREATH else 1.8)))
	_depth += _rush * delta
	# The faster, the more the picture trembles.
	if _rush > 1.2:
		quake(0.05, (_rush - 1.0) * 1.3)
	_move(delta)
	_step_cloth(delta)
	_look = move_toward(_look, clampf((hero_at.x - 240.0) / 90.0, -1.0, 1.0) + 1.0, delta * 4.0)
	for thing: Array in _decor:
		thing[1].y -= thing[2] * _rush * delta
		if thing[1].y < -130 * thing[3]:
			thing[1] = Vector2(randf_range(-40, 520) if thing[3] < 2 else [-70.0, 550.0][randi() % 2], 360 * thing[3])
	if time - delta < OPENS and time >= OPENS:
		Sound.play("eyeopen")
		quake(0.5, 2.5)
	_spawn()
	_step_things(delta)
	_step_rushes(delta)
	_step_belt(delta)
	_step_slab(delta)
	_step_bolt(delta)
	if randf() < delta * 14.0 * _rush:
		strew(1, _body() + Vector2(randf_range(-10, 10), -14), Vector2(0, -230.0 * _rush), 24.0, PINK if randf() < 0.3 else STONE, 0.0)
	if time >= LENGTH:
		done = true


func _move(delta: float) -> void:
	_spin = maxf(_spin - delta, 0.0)
	var grip := HEAVY * (0.3 if _spin > 0.15 else 1.0)
	var home := 112.0 if time < STORM else 126.0 if time < BREATH else 96.0 if time < BURST else 112.0
	var push := Vector2(stick.x * PACE, stick.y * PACE * 0.6)
	if absf(stick.y) < 0.25:
		push.y = (home - hero_at.y) * 2.2
	if time > SWALLOW:
		push = (Vector2(240, 176) - hero_at) * 3.0
	_speed = _speed.lerp(push, 1.0 - exp(-delta * grip))
	hero_at += _speed * delta
	var inside := hero_at.clamp(Vector2(20, 82), Vector2(460, 190))
	if inside.x != hero_at.x:
		_speed.x = 0.0
	hero_at = inside
	if absf(stick.x) > 0.25 and _spin <= 0:
		facing = signf(stick.x)
	if _spin > 0:
		pose("fall-hit")
	elif absf(_speed.x) > 60:
		pose("fall-lean")
	else:
		pose("fall")


## A ribbon of cloth that the wind pulls up behind the hero.
func _step_cloth(delta: float) -> void:
	_cloth[0] = _body() + Vector2(-3.0 * facing, -8).rotated(_lean())
	for i in range(1, _cloth.size()):
		var flutter := sin(time * 17.0 - i * 1.1) * (1.0 + i * 0.6) * minf(_rush, 1.4)
		var to := _cloth[i - 1] + Vector2(flutter - _speed.x * 0.012, -2.0 - 4.6 * minf(_rush, 1.5))
		_cloth[i] = _cloth[i].lerp(to, 1.0 - exp(-delta * 26.0))


func _lean() -> float:
	return clampf(_speed.x * 0.0032, -0.6, 0.6) if _spin <= 0 else _spin / 0.8 * TAU * 1.5 * -signf(_speed.x + 0.01)


## The middle of the body.
func _body() -> Vector2:
	return hero_at + Vector2(0, -28)


## Knocked away from what struck, and spinning.
func _struck(share: float, from := Vector2.INF) -> void:
	if not hurt(share):
		return
	_hit = time
	_spin = 0.8
	quake(0.3, 5.0)
	var away := Vector2(1.0 if _body().x >= from.x else -1.0, -0.5) if from != Vector2.INF else Vector2(-facing, -0.4)
	_speed = away * 230.0
	strew(14, _body(), Vector2.ZERO, 170.0, PINK, 0.0)
	Sound.play("guardstrike")


## Something large went by a hand away.
func _missed(at: Vector2) -> void:
	quake(0.14, 2.5)
	strew(9, (at + _body()) / 2.0, Vector2(0, -260), 40.0, PINK, 0.0)
	Sound.play("arrow")


func _spawn() -> void:
	while _plan < PLAN.size() and time >= PLAN[_plan][0]:
		# A rule of the hall leaves no room for a row beside it.
		if _belt.is_empty() or PLAN[_plan][1] != "row":
			_bring(PLAN[_plan][1])
		_plan += 1


func _bring(what: String) -> void:
	match what:
		"few":
			for side: float in [-1.0, 1.0]:
				_things.append(["fall-block-1", Vector2(clampf(hero_at.x + side * 95.0, 24.0, 456.0), 320.0 + side * 18.0), 0.0, false])
		"row":
			# A row of wreckage with one way through, never far from the hero.
			var lanes := 8
			var gap := clampi(int(hero_at.x / 60.0) + [-2, 2][randi() % 2], 1, lanes - 2)
			var kinds := ["fall-block-0", "fall-block-1", "fall-block-2", "fall-column", "fall-bar"]
			for i in range(-1, lanes + 1):
				if absi(i - gap) > 1:
					_things.append([kinds[randi() % kinds.size()], Vector2(30.0 + i * 60.0 + randf_range(-6, 6), 326.0 + randf_range(0, 40)), 0.0, false])
		"rush":
			_rushes.append([["fall-block-2", "fall-column", "fall-card", "fall-block-2"][randi() % 4], Vector2(clampf(hero_at.x + _speed.x * 0.3, 40.0, 440.0), clampf(_body().y, 66.0, 140.0)), 0.0, false])
		"feathers":
			for i in 5:
				_blows.append(["feather", -0.2 * i, clampf(hero_at.x + (i - 2) * 48.0 + _speed.x * 0.3, 16.0, 464.0)])
		"gaze":
			_blows.append(["gaze", 0.0, clampf(hero_at.x, 90.0, 390.0)])
			Sound.play("gaze")
		"swords":
			for i in 3:
				_things.append(["fall-sword", Vector2(clampf(hero_at.x + (i - 1) * 74.0, 20.0, 460.0), 330.0 + i * 70.0), 0.0, false])


func _step_things(delta: float) -> void:
	for thing: Array in _things.duplicate():
		thing[2] += delta
		var row: Array = PIECES[thing[0]]
		thing[1].y -= row[1] * _rush * delta
		var off: Vector2 = (thing[1] - _body()).abs()
		if off.x < row[0].x + 6 and off.y < row[0].y + 10:
			thing[3] = true
			_struck(0.75, thing[1])
		elif not thing[3] and thing[1].y < _body().y:
			thing[3] = true
			if off.x < row[0].x + 24:
				_missed(thing[1])
		if thing[1].y < -80:
			_things.erase(thing)
	for blow: Array in _blows.duplicate():
		blow[1] += delta
		var age: float = blow[1]
		if blow[0] == "feather":
			if age > 0.75:
				var y := feather_y(age)
				if absf(blow[2] - _body().x) < 11 and absf(y - _body().y) < 34:
					_struck(0.7, Vector2(blow[2], y))
				if y < -90:
					_blows.erase(blow)
		else:
			if age > 1.05 and age < 1.45 and absf(blow[2] - _body().x) < 66:
				_struck(0.9, Vector2(blow[2], 0))
			if age > 1.05 and age - delta <= 1.05:
				quake(0.4, 3.5)
				Sound.play("belllow")
			if age > 1.8:
				_blows.erase(blow)


## How large something out of the deep is by now: 1 when it is level with the hero, then past.
static func near(age: float) -> float:
	return 0.14 / maxf(1.0 - age / RUSH * 0.86, 0.02)


func rush_at(row: Array) -> Vector2:
	return Vector2(240, 262).lerp(row[1], near(row[2]))


## Whether it is level with the hero then.
static func level(age: float) -> bool:
	return near(age) > 0.78 and near(age) < 1.3


func _step_rushes(delta: float) -> void:
	for row: Array in _rushes.duplicate():
		row[2] += delta
		if level(row[2]):
			var off: Vector2 = (rush_at(row) - _body()).abs()
			if off.x < RUSH_SIZE.x and off.y < RUSH_SIZE.y:
				row[3] = true
				_struck(0.9, row[1])
		elif near(row[2]) >= 1.3 and not row[3]:
			row[3] = true
			quake(0.2, 3.5)
			if (row[1] as Vector2).distance_to(_body()) < 110:
				_missed(row[1])
		if near(row[2]) > 6.0:
			_rushes.erase(row)


func feather_y(age: float) -> float:
	return 300.0 - (age - 0.75) * 560.0


func belt_y() -> float:
	return 330.0 - maxf(_belt[1], 0.0) * 230.0


func _step_belt(delta: float) -> void:
	if time > STORM + 0.05 and time - delta <= STORM + 0.05 and not fresh:
		# Who has been here before also meets a rule of the hall.
		_belt = ["stop" if randf() < 0.5 else "run", -0.9, 0]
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


## A piece of the hall's own floor comes up slowly, and then the hero goes through it.
func _step_slab(delta: float) -> void:
	if _burst >= 0:
		_burst += delta
	_slab = time > BREATH + 0.1 and _burst < 0
	if time < BURST or _burst >= 0:
		return
	_burst = 0.0
	_slab = false
	_still = 0.17
	quake(0.7, 8.0)
	Sound.play("riftbreak")
	Sound.play("guardslam")
	for x in 22:
		for y in 3:
			var from := Vector2(10 + x * 22.0, hero_at.y + 8.0 + y * 16.0)
			var out := (from - hero_at) * Vector2(2.6, 1.0)
			_cells.append([from, out + Vector2(randf_range(-60, 60), randf_range(-420, -160)), randf_range(-9, 9), Vector2(x * 20.0, y * 16.0)])
	strew(60, hero_at, Vector2(0, -160), 330.0, STONE + PINK, 0.0)


func slab_y() -> float:
	var share := clampf((time - BREATH - 0.1) / (BURST - BREATH - 0.1), 0.0, 1.0)
	return lerpf(345.0, hero_at.y + 4.0, 0.42 * minf(share * 2.4, 1.0) if share < 0.7 else 0.42 + 0.58 * pow((share - 0.7) / 0.3, 2.0))


func _step_bolt(delta: float) -> void:
	_bolt_left -= delta
	if time > STORM and time < BREATH and _bolt_left < -0.5 and randf() < delta * 1.6:
		_bolt_left = 0.22
		_bolt = PackedVector2Array()
		var at := Vector2(randf_range(0, 480), -10)
		while at.y < 200:
			_bolt.append(at)
			at += Vector2(randf_range(-22, 22), randf_range(12, 26))
		quake(0.12, 1.5)


# --- drawing ---

func _draw() -> void:
	var shift := fposmod(_depth * 46.0, 270.0)
	tile("bg-fall-space", 0, 0.0, Color.WHITE, -shift)
	tile("bg-fall-space", 0, 0.0, Color.WHITE, 270.0 - shift)
	if _bolt_left > 0 and _bolt.size() > 1:
		draw_polyline(_bolt, Color(0.5, 0.35, 0.9, _bolt_left * 3.0), 3.0)
		draw_polyline(_bolt, Color(0.85, 0.75, 1.0, _bolt_left * 3.5), 1.0)
	for thing: Array in _decor:
		if thing[3] < 2:
			frame_of(thing[0], 0, thing[1], Color(0.78, 0.72, 0.95), 1.0, sin(time * 0.4 + thing[2]) * 0.12)
	_draw_lines(false)
	_draw_eye()
	for row: Array in _rushes:
		if near(row[2]) < 1.0:
			_draw_rush(row)
	for blow: Array in _blows:
		_draw_blow(blow)
	for thing: Array in _things:
		# A tail of light says how fast it comes.
		for n in 3:
			draw_rect(Rect2(thing[1] + Vector2(-9 + n * 8, 16), Vector2(1, 14.0 * _rush + n * 5)), Color(1.0, 0.45, 0.8, 0.35))
		frame_of(thing[0], now(thing[0], thing[2]), thing[1], Color.WHITE, 1.0, sin(thing[2] * 2.0 + thing[1].x) * 0.3 if thing[0] != "fall-sword" else 0.0)
	if _slab:
		_draw_slab()
	_draw_cloth()
	var swallowed := clampf((time - SWALLOW) / (LENGTH - SWALLOW), 0.0, 1.0)
	draw_hero(lerpf(LARGE, 0.45, swallowed * swallowed), Vector2(1.0 - 0.06 * minf(_rush, 1.6), 1.0 + 0.09 * minf(_rush, 1.6)), _lean())
	for cell: Array in _cells:
		var at: Vector2 = cell[0] + cell[1] * _burst
		if at.y > -40:
			piece_of("scene-arena-gvard-3", 0, Rect2(SLAB.position + cell[3], Vector2(20, 16)), at, cell[2] * _burst, Color.WHITE, 1.1 + _burst)
	for row: Array in _rushes:
		if near(row[2]) >= 1.0:
			_draw_rush(row)
	_draw_belt()
	draw_bits()
	for thing: Array in _decor:
		if thing[3] >= 2:
			frame_of(thing[0], 0, thing[1], Color(0.07, 0.05, 0.12), thing[3])
	_draw_lines(true)
	if _rush > 1.2:
		# In the dive everything runs out of the eye.
		for i in 30:
			var way := Vector2.from_angle(-PI * (i + 0.5) / 30.0)
			var near := fposmod(i * 0.377 + _depth * 0.9, 1.0)
			var from := Vector2(240, 262) + way * (70.0 + 420.0 * near * near)
			draw_line(from, from + way * (10.0 + 90.0 * near), Color(Color("ff8ad0") if i % 4 == 0 else Color("cfd6ff"), 0.15 + 0.4 * near), 1.0 + near)
	tile("fx-fall-lines", now("fx-fall-lines", _depth * 1.4), 0.0, Color(1, 1, 1, clampf(_rush - 0.2, 0.0, 1.0)))


func _draw_eye() -> void:
	var grown := 0.92 + 0.36 * minf(time / SWALLOW, 1.0)
	var middle := HEIGHT - 70.0 * grown + 46.0 - 30.0 * minf(time / SWALLOW, 1.0)
	if time > SWALLOW:
		var share := (time - SWALLOW) / (LENGTH - SWALLOW)
		share *= share
		grown = lerpf(grown, 2.75, share)
		middle = lerpf(middle, 165.0 - 30.0 * 2.75, share)
	var eye := Vector2(240, middle)
	if time < OPENS:
		frame_of("fall-eye-blink", 2, eye + Vector2(0, 14), Color(0.6, 0.5, 0.65), grown)
	elif time < OPENS + 0.5:
		frame_of("fall-eye-blink", 3 + mini(int((time - OPENS) * 6.0), 2), eye, Color.WHITE, grown)
	elif fmod(time, 5.0) < 0.4 and time < SWALLOW - 1.0:
		frame_of("fall-eye-blink", mini(int(fmod(time, 5.0) * 15.0), 5), eye, Color.WHITE, grown)
	elif absf(_look - 1.0) > 0.35:
		frame_of("fall-eye-look", 0 if _look < 1.0 else 2, eye, Color.WHITE, grown)
	else:
		frame_of("fall-eye-idle", now("fall-eye-idle", time), eye, Color.WHITE, grown)


func _draw_lines(front: bool) -> void:
	var high := HEIGHT + 200.0
	var wide := WIDTH + spare * 2
	for i in 12 if front else 22:
		var fast := (2.6 if front else 1.1) + (i % 5) * 0.3
		var x := fposmod(i * (211.7 if front else 97.3), wide) - spare
		var y := high - fposmod(i * 131.0 + _depth * 250.0 * fast, high) - 100.0
		var long := (30.0 + (i % 4) * 18.0) * _rush * (1.4 if front else 0.7)
		if front and absf(x - 240) < 90:
			continue
		draw_rect(Rect2(round(x), round(y), 2 if front else 1, long), Color(0.8, 0.85, 1.0, (0.24 if front else 0.13) * minf(_rush, 1.4)))


func _draw_cloth() -> void:
	for n in 3:
		for i in range(1, _cloth.size()):
			draw_line(_cloth[i - 1] + Vector2([0, 0, -1][n], 0), _cloth[i] + Vector2([0, 0, -1][n], 0), CLOTH[n], maxf([8.0, 6.0, 2.0][n] - i * 0.6, 1.0))


func _draw_rush(row: Array) -> void:
	var size := near(row[2])
	var at := rush_at(row)
	if size < 1.0:
		# Four corners close on the place where it will be level.
		var half: Vector2 = RUSH_SIZE * (1.0 + 1.1 * (1.0 - row[2] / RUSH))
		var light := Color(1.0, 0.4, 0.75) if int(row[2] * 12.0) % 2 else Color(1.0, 0.9, 0.97)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var tip: Vector2 = (row[1] + corner * half).round()
			draw_line(tip, tip - Vector2(corner.x * 13, 0), light, 2.0)
			draw_line(tip, tip - Vector2(0, corner.y * 13), light, 2.0)
	var tint := Color.WHITE
	if size < 0.6:
		tint = Color(0.5, 0.42, 0.65).lerp(Color.WHITE, size / 0.6)
	elif size > 1.3:
		tint = Color(0.12, 0.08, 0.18, clampf(4.0 / size - 0.5, 0.0, 1.0))
	frame_of(row[0], now(row[0], row[2]), at, tint, size * (2.0 if row[0] != "fall-card" else 1.5), row[2] * 1.3)


func _draw_slab() -> void:
	var y := slab_y()
	var share := clampf((time - BREATH) / (BURST - BREATH), 0.0, 1.0)
	for n in range(-1, 2):
		var at := Vector2(240 + n * 440, y + 28)
		if absf(at.x - 240) < 240 + spare + 220:
			piece_of("scene-arena-gvard-3", 0, SLAB, at + Vector2(0, 8), 0.0, Color(0.35, 0.3, 0.45))
			piece_of("scene-arena-gvard-3", 0, SLAB, at)
	draw_rect(Rect2(-spare, y + 3, WIDTH + spare * 2, 2), Color("ff5cb8"))
	draw_rect(Rect2(-spare, y + 5, WIDTH + spare * 2, 1), Color("ffd0ec"))
	# It hums and splits under the shadow of the one who falls.
	var wide := 26.0 * share
	draw_rect(Rect2(hero_at.x - wide, y + 9, wide * 2, 4), Color(0.03, 0.02, 0.07, 0.6))
	for i in 9:
		var out := Vector2.from_angle(PI * (i + 0.5) / 9.0) * Vector2(80, 34) * share * share
		draw_line(Vector2(hero_at.x, y + 8), Vector2(hero_at.x, y + 8) + out * 0.5 + Vector2(sin(i * 9.0) * 5, 0), Color("ffd0ec"), 2.0)
		draw_line(Vector2(hero_at.x, y + 8) + out * 0.5 + Vector2(sin(i * 9.0) * 5, 0), Vector2(hero_at.x, y + 8) + out, Color("ff5cb8"), 1.0)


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
			var passed := (_body().y + 6 - y) / 230.0
			frame_of("fx-%s-belt-%s" % [kind, "pass" if _belt[2] == 1 else "fail"], mini(int(passed * 14.0), 5), at)
