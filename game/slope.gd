extends "res://game/rule.gd"
## The hall gets another "down": the hero is thrown to a wall, and the wall bites a moment later.
## The last throw takes the guard along.

const TURN := 1.75
const THROW := 0.55
const FLIGHT := 0.3
const BAND := 34.0
const BITE := 0.1
const LEFT_OPEN := 1.6

## Where it throws, turn by turn.
var ways: Array[Vector2] = []
## Whether he goes too the last time.
var both := true


func begin(hero: Node2D) -> void:
	if not ways.is_empty():
		return
	var side := Vector2.RIGHT if hero.position.x < 240 else Vector2.LEFT
	ways = [side, Vector2.DOWN, -side]


func length() -> float:
	return ways.size() * TURN + (LEFT_OPEN if both else 0.15)


func band(way: Vector2) -> Rect2:
	if way.x != 0:
		return Rect2(FLOOR.position.x if way.x < 0 else FLOOR.end.x - BAND, FLOOR.position.y, BAND, FLOOR.size.y)
	return Rect2(FLOOR.position.x, FLOOR.position.y if way.y < 0 else FLOOR.end.y - BAND, FLOOR.size.x, BAND)


func hurts(spot: Vector2, at: float) -> bool:
	for i in ways.size():
		var bite := (i + 1) * TURN
		if at >= bite and at < bite + BITE and band(ways[i]).grow(1).has_point(spot):
			return true
	return false


func _pass(from: float, hero: Node2D) -> void:
	for i in ways.size():
		var begins := i * TURN
		if _crossed(from, begins + 0.01):
			Sound.play("bosswarn")
		if _crossed(from, begins + THROW):
			hero.break_dash()
			# Nothing bites in the air, not even he.
			hero.leap(Vector2.ZERO, 0.45)
			hero.glide(ways[i] * 480.0, FLIGHT)
			Sound.play("dash")
			if both and i == ways.size() - 1 and guard:
				guard.thrown(ways[i], TURN - THROW + LEFT_OPEN)
		if _crossed(from, begins + THROW + FLIGHT):
			jolt.emit()
			Sound.play("block")
		if _crossed(from, begins + TURN):
			jolt.emit()
			Sound.play("explosion")


func _draw() -> void:
	var turn := mini(int(_age / TURN), ways.size() - 1)
	var at := _age - turn * TURN
	if turn > 0 and at < 0.2:
		draw_rect(band(ways[turn - 1]), Color(PALE, 0.9 - at * 4.0))
	if at > TURN:
		if at < TURN + 0.2:
			draw_rect(band(ways[turn]), Color(PALE, 0.9 - (at - TURN) * 4.0))
		return
	var way := ways[turn]
	var area := band(way)
	var done := at / TURN
	draw_rect(area, Color(RED, 0.16))
	# It fills from the wall outwards.
	var full := area
	if way.x != 0:
		full.size.x *= done
		full.position.x = area.position.x if way.x < 0 else area.end.x - full.size.x
	else:
		full.size.y *= done
		full.position.y = area.position.y if way.y < 0 else area.end.y - full.size.y
	draw_rect(full, Color(RED, 0.4))
	draw_rect(area, Color(RED, 0.95), false, 2.0)
	# Teeth along the edge that has to be crossed: not by the colour alone.
	var across := way.orthogonal()
	var edge := area.get_center() - way * BAND / 2.0
	var half := (area.size.y if way.x != 0 else area.size.x) / 2.0
	var n := -half + 8.0
	while n < half:
		var root := edge + across * n
		draw_colored_polygon(PackedVector2Array([root - across * 5.0, root + across * 5.0, root + way * 8.0]), Color(RED, 0.95))
		n += 16.0
	if at > THROW + FLIGHT:
		return
	# The arrows run where everything is about to fall.
	var fade := minf(at * 6.0, 1.0) * clampf((THROW + FLIGHT - at) * 6.0, 0.0, 1.0)
	var picture := SpriteLibrary.frame("fx-run-arrow", int(at * 12.0) % 4)
	var pace := at * (60.0 if at < THROW else 460.0)
	for row in 3:
		for column in 4:
			var along := fposmod(column * 120.0 + row * 45.0 + pace, 480.0) - 240.0
			var side := (row - 1) * (84.0 if way.x != 0 else 140.0)
			var place := Vector2(240, 144) + way * along + across * side
			if FLOOR.grow(-14).has_point(place):
				draw_set_transform(place, way.angle(), Vector2.ONE * 1.6)
				draw_texture(picture, -picture.get_size() / 2.0, Color(1, 1, 1, 0.95 * fade))
	draw_set_transform(Vector2.ZERO)
