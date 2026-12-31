extends "res://game/rule.gd"
## The floor is a clock and he stands in the middle of it. Four hands tick from hour to hour, and the
## hour that comes next burns; the one just struck is safe. At the end every other hour strikes at once.

const CENTRE := Vector2(240, 150)
const HOUR := PI / 6.0
const RISE := 1.2
const TICK := 0.95
const TICKS := 5
const TURN_BACK := 1.0
const BACK := 3
const LAST := 2.4
const BITE := 0.1
const REACH := 330.0
## So much of the edge of an hour forgives.
const EDGE := 5.0

## Whether the hands also run back.
var backwards := true
## Only the last stroke, with so long a warning.
var only_last := 0.0
## Where the hour that is safe at the last stroke lies, in radians, if only that one is struck.
var turned := 0.0
## Strokes: [moment, seconds of warning, which hours of every three, whether all the others instead].
var _strokes: Array = []
var _slices: Array = []


func begin(_hero: Node2D) -> void:
	# Many strokes in one blow: each weighs less.
	weight = 0.6
	if only_last > 0:
		_strokes = [[only_last + 0.1, only_last, 0, true]]
	else:
		var hour := 0
		var at := RISE
		for i in TICKS:
			at += TICK
			hour = posmod(hour + 1, 3)
			_strokes.append([at, TICK, hour, false])
		if backwards:
			at += TURN_BACK - TICK
			for i in BACK:
				at += TICK
				hour = posmod(hour - 1, 3)
				_strokes.append([at, TICK, hour, false])
		_strokes.append([at + LAST, LAST, hour, true])
	for hour in 12:
		var slice := PackedVector2Array([Vector2.ZERO])
		for n in 5:
			slice.append(Vector2.from_angle(turned + (hour - 0.5 + n / 4.0) * HOUR) * REACH)
		var parts := Geometry2D.intersect_polygons(slice, PackedVector2Array([FLOOR.position - CENTRE, Vector2(FLOOR.end.x, FLOOR.position.y) - CENTRE,
			FLOOR.end - CENTRE, Vector2(FLOOR.position.x, FLOOR.end.y) - CENTRE]))
		_slices.append(parts[0] if not parts.is_empty() else PackedVector2Array())


func length() -> float:
	return _strokes[-1][0] + 0.3


func last_moment() -> float:
	return _strokes[-1][0]


## How far a point lies inside the hours of this stroke; 0 where it is safe.
func _depth(stroke: Array, spot: Vector2) -> float:
	var off := spot - CENTRE
	var part := fposmod(off.angle() - turned + HOUR / 2.0, HOUR * 3.0) / HOUR
	var inside: bool = (int(part) == stroke[2]) != stroke[3]
	if not inside:
		return 0.0
	var low: float = stroke[2] if not stroke[3] else stroke[2] + 1
	var wide := 1.0 if not stroke[3] else 2.0
	var into := fposmod(part - low, 3.0)
	return off.length() * sin(minf(minf(into, wide - into) * HOUR, PI / 2.0))


## How far it is out of what burns now.
func way_out(spot: Vector2) -> float:
	for stroke: Array in _strokes:
		if _age < stroke[0]:
			return _depth(stroke, spot) if _age >= stroke[0] - stroke[1] else 0.0
	return 0.0


func hurts(spot: Vector2, at: float) -> bool:
	for stroke: Array in _strokes:
		if at >= stroke[0] and at < stroke[0] + BITE and _depth(stroke, spot) > EDGE:
			return true
	return false


func _pass(from: float, hero: Node2D) -> void:
	for stroke: Array in _strokes:
		if _crossed(from, stroke[0]):
			Sound.play("explosion" if stroke[3] else "block")
			if stroke[3]:
				jolt.emit()
		if stroke[3] and _crossed(from, stroke[0] - stroke[1]):
			Sound.play("bosswarn")


func _draw() -> void:
	draw_set_transform(CENTRE)
	var clock := SpriteLibrary.frame("fx-rewind-clock", 0)
	var shown := minf(_age / 0.6, 1.0)
	draw_texture(clock, -clock.get_size() / 2.0, Color(1, 1, 1, 0.45 * shown))
	var struck := -1
	var next: Array = []
	for stroke: Array in _strokes:
		if _age >= stroke[0]:
			if not stroke[3]:
				struck = stroke[2]
			var since: float = _age - stroke[0]
			if since < 0.25:
				_fill(stroke, 1.0, Color(PALE, 0.95 - since * 3.8))
		elif next.is_empty():
			next = stroke
	if only_last > 0:
		struck = 0
	if not next.is_empty() and _age >= next[0] - next[1]:
		var done: float = 1.0 - (next[0] - _age) / next[1]
		_fill(next, 1.0, Color(RED, 0.16))
		_fill(next, done, Color(RED, 0.4))
		for hour in 12:
			if (hour % 3 == next[2]) != next[3]:
				draw_polyline(_slices[hour] + PackedVector2Array([Vector2.ZERO]), Color(RED, 0.9), 1.0)
	elif not next.is_empty() and backwards and struck >= 0:
		# Between the two ways round: it is about to run back.
		var arrow := SpriteLibrary.frame("fx-rewind-arrow", int(_age * 12.0) % 8)
		draw_texture(arrow, -arrow.get_size() / 2.0 + Vector2(0, 40))
	# The hour just struck: a pale edge, and the hand itself.
	if struck < 0:
		return
	for hour in range(struck, 12, 3):
		draw_polyline(_slices[hour] + PackedVector2Array([Vector2.ZERO]), Color(PALE, 0.9), 2.0)
		var way := Vector2.from_angle(turned + hour * HOUR)
		draw_line(way * 34.0, way * 104.0, LINE, 7.0)
		draw_line(way * 34.0, way * 104.0, PALE, 3.0)
		draw_colored_polygon(PackedVector2Array([way * 118.0, way * 100.0 + way.orthogonal() * 8.0, way * 100.0 - way.orthogonal() * 8.0]), PALE)


func _fill(stroke: Array, share: float, tint: Color) -> void:
	if share <= 0.02:
		return
	for hour in 12:
		if (hour % 3 == stroke[2]) != stroke[3] and _slices[hour].size() > 2:
			var part: PackedVector2Array = _slices[hour].duplicate()
			for i in part.size():
				part[i] *= share
			draw_colored_polygon(part, tint)
