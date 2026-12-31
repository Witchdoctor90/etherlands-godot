extends "res://game/rule.gd"
## He tears his own bar of health off the screen and sweeps the hall with it. What he still has bites;
## what the hero has already taken from him is the way through. When little is left he throws the stub.

const GRAB := 0.6
const THICK := 9.0
const TOP := 8.0
const LOW := 280.0
const STUB := 112.0
const THROWS := 5

var form := 2
## Asked for how full his bar is on the screen, which is not the same as his health.
var bar := Callable()
## How often the stub is thrown.
var thrown := THROWS
## Sweeps: [moment the warning begins, moment it moves, moment it is across, from y, to y, layout].
## Layouts: "side" (all at one wall), "middle", "walls" (half at each), "hero" (thrown at them).
var _sweeps: Array = []
var _gap_left := true
var _aims: Array[float] = []


func begin(hero: Node2D) -> void:
	_gap_left = hero.position.x < 240
	var at := GRAB
	if form == 4:
		for i in thrown:
			var pace := 230.0 + i * 15.0
			var down := i % 2 == 0
			_sweeps.append([at, at + 0.95, at + 0.95 + (LOW - TOP) / pace, TOP if down else LOW, LOW if down else TOP, "hero"])
			at = _sweeps[-1][2]
		_aims.resize(thrown)
		_aims.fill(hero.position.x)
		return
	var plan := [["side", 1.6, 150.0], ["middle", 1.3, 150.0]] if form == 2 else [["side", 1.6, 175.0], ["middle", 1.2, 175.0], ["walls", 1.8, 175.0]]
	for i in plan.size():
		var down := i % 2 == 0
		var moves: float = at + plan[i][1]
		_sweeps.append([at, moves, moves + (LOW - TOP) / plan[i][2], TOP if down else LOW, LOW if down else TOP, plan[i][0]])
		at = _sweeps[-1][2]


func length() -> float:
	return _sweeps[-1][2] + 0.25


func share() -> float:
	return clampf(bar.call() if bar.is_valid() else guard.hp / guard.max_hp, 0.0, 0.78) if guard else 0.6


func _sweep_at(at: float) -> int:
	for i in _sweeps.size():
		if at < _sweeps[i][2]:
			return i
	return _sweeps.size() - 1


func height(at: float) -> float:
	var sweep: Array = _sweeps[_sweep_at(at)]
	return lerpf(sweep[3], sweep[4], clampf(inverse_lerp(sweep[1], sweep[2], at), 0.0, 1.0))


## The parts of it that bite: [from x, to x].
func parts(i: int) -> Array:
	var wide := share() * FLOOR.size.x
	match _sweeps[i][5]:
		"side":
			return [[FLOOR.end.x - wide, FLOOR.end.x]] if _gap_left else [[FLOOR.position.x, FLOOR.position.x + wide]]
		"middle":
			return [[240.0 - wide / 2, 240.0 + wide / 2]]
		"walls":
			return [[FLOOR.position.x, FLOOR.position.x + wide / 2], [FLOOR.end.x - wide / 2, FLOOR.end.x]]
	wide = clampf(wide, 48.0, STUB)
	return [[_aims[i] - wide / 2, _aims[i] + wide / 2]]


func hurts(spot: Vector2, at: float) -> bool:
	if at < GRAB or at > _sweeps[-1][2]:
		return false
	var i := _sweep_at(at)
	if at < _sweeps[i][1] or absf(height(at) - spot.y) > THICK:
		return false
	return parts(i).any(func(part: Array) -> bool: return spot.x > part[0] + 4 and spot.x < part[1] - 4)


func _pass(from: float, hero: Node2D) -> void:
	if _crossed(from, 0.02):
		Sound.play("sword")
	for i in _sweeps.size():
		if _crossed(from, _sweeps[i][0]):
			if form == 4:
				_aims[i] = hero.position.x
			Sound.play("bosswarn")
		if _crossed(from, _sweeps[i][1]):
			Sound.play("sword")
			jolt.emit()


func _draw() -> void:
	if _age < GRAB:
		# From its place at the top of the screen it grows as wide as the hall.
		var grown := _age / GRAB
		var wide := lerpf(100.0, FLOOR.size.x, grown * grown)
		_bar(240.0 - wide / 2, 240.0 + wide / 2, lerpf(-8.0, TOP, grown), [[240.0 - wide / 2, 240.0 - wide / 2 + wide * share()]])
		return
	if _age > _sweeps[-1][2]:
		return
	var i := _sweep_at(_age)
	var sweep: Array = _sweeps[i]
	var y := height(_age)
	var bites := parts(i)
	# The floor it is about to pass over.
	var ahead := Rect2(0, minf(y, sweep[4]), 0, absf(sweep[4] - y)).intersection(Rect2(-600, FLOOR.position.y, 1700, FLOOR.size.y))
	var lit: float = clampf(inverse_lerp(sweep[0], sweep[1], _age), 0.0, 1.0)
	for part: Array in bites:
		var from: float = maxf(part[0], FLOOR.position.x)
		var to: float = minf(part[1], FLOOR.end.x)
		var top := minf(y, sweep[4])
		var floor_part := Rect2(from, top, to - from, absf(sweep[4] - y)).intersection(FLOOR)
		draw_rect(floor_part, Color(RED, 0.1 + 0.16 * lit))
		for x: float in [from, to]:
			if x > FLOOR.position.x + 1 and x < FLOOR.end.x - 1:
				draw_dashed_line(Vector2(x, floor_part.position.y), Vector2(x, floor_part.end.y), Color(RED, 0.95), 2.0, 8.0)
	var tremble := randf_range(-1.0, 1.0) if _age < sweep[1] and lit > 0.6 else 0.0
	if sweep[5] == "hero":
		_bar(bites[0][0], bites[0][1], y + tremble, bites)
	else:
		_bar(FLOOR.position.x, FLOOR.end.x, y + tremble, bites)


## The frame from end to end, hollow but for what is left of him.
func _bar(from: float, to: float, y: float, full: Array) -> void:
	var frame := Rect2(from, y - 7, to - from, 14)
	draw_rect(frame.grow(2), Color(LINE, 0.55))
	draw_rect(frame, Color("d9ccff"), false, 2.0)
	for part: Array in full:
		var box := Rect2(part[0], y - 7, part[1] - part[0], 14)
		draw_rect(box.grow(2), LINE)
		draw_rect(box, Color("c92a42"))
		draw_rect(Rect2(box.position, Vector2(box.size.x, 3)), Color("ffb0c0"))
		draw_rect(Rect2(box.position + Vector2(0, 3), Vector2(box.size.x, 3)), Color("ff5468"))
		# Its edge is torn.
		var x: float = part[0] + 6
		while x < part[1] - 2:
			for side: float in [-1.0, 1.0]:
				var root := y + side * 9.0
				draw_colored_polygon(PackedVector2Array([Vector2(x - 5, root), Vector2(x + 5, root), Vector2(x, root + side * 7.0)]), Color("ff5468"))
			x += 14.0
