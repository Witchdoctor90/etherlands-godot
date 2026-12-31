extends "res://game/flat_world.gd"
## The way to the guard, seen from the side: an arcade over the abyss where the world has begun to
## come apart. Nothing here can hurt; a gap in the floor teaches to jump.

const FLOOR := 232.0
const PACE := 118.0
const GRAVITY := 640.0
const LEAP := 250.0
## The holes of the floor in each length of it: where the art has them.
const HOLE := Vector2(334, 392)

var length := 1560.0
var _x := 60.0
var _y := FLOOR
var _speed := 0.0
var _wish := 0.0
var _safe := 60.0
var _follower := 0.0


func begin() -> void:
	length = 1560.0 if fresh else 1000.0
	SpriteLibrary.warm(["bg-rift-far", "bg-rift-mid", "bg-rift-near", "bg-rift-front", "bg-rift-glitch", "bg-rift-tall", "bg-rift-eye"])
	pose("side-idle")


func jump() -> void:
	_wish = 0.14


func over_hole(x: float) -> bool:
	var at := fposmod(x, WIDTH)
	return at > HOLE.x and at < HOLE.y


func _live(delta: float) -> void:
	_wish -= delta
	var way := signf(stick.x) if absf(stick.x) > 0.25 else 0.0
	_x = maxf(_x + way * PACE * delta, 40.0)
	if way != 0:
		facing = way
	var standing := _y >= FLOOR and not over_hole(_x) and _speed >= 0
	if standing:
		_y = FLOOR
		_speed = 0.0
		_safe = _x
		if _wish > 0:
			_wish = 0.0
			_speed = -LEAP
			Sound.play("jump")
			pose("jump")
		else:
			pose("side-run" if way != 0 else "side-idle")
	else:
		_speed += GRAVITY * delta
		if _speed > 0:
			pose("air")
	if _speed != 0 or not standing:
		_y += _speed * delta
	# Falling here only sets one back.
	if _y > HEIGHT + 60:
		_x = _safe - facing * 14
		_y = FLOOR
		_speed = 0.0
		Sound.play("fall")
	_follower = move_toward(_follower, _x - 210.0, 88.0 * delta)
	hero_at = Vector2(150, _y)
	if _x >= length:
		done = true


func _draw() -> void:
	var seen := _x - 150.0
	var dark := clampf(_x / length, 0.0, 1.0)
	tile("bg-rift-far", now("bg-rift-far", time), seen * 0.15)
	# Those who walk behind the arcade.
	for walker: Array in [["bg-rift-tall", 420.0, 0.42], ["bg-rift-eye", 860.0, 0.36], ["bg-rift-crawl", 1240.0, 0.45]]:
		var at := Vector2(walker[1] - seen * walker[2] * 1.4, 150)
		if absf(at.x - WIDTH / 2) < WIDTH / 2 + spare + 160:
			frame_of(walker[0], now(walker[0], time), at, Color(0.8, 0.7, 0.9, 0.85))
	tile("bg-rift-mid", 0, seen * 0.5)
	for i in 3:
		var at := Vector2(430.0 + i * 430.0 - seen, 120)
		if absf(at.x - WIDTH / 2) < WIDTH / 2 + spare + 80:
			frame_of("fx-rift-memory-%d" % i, now("fx-rift-memory-0", time), at)
	frame_of("bg-rift-follower", now("bg-rift-follower", time), Vector2(_follower - seen, FLOOR - 74), Color(1, 1, 1, 0.9))
	tile("bg-rift-near", 0, seen)
	draw_hero()
	tile("bg-rift-front", 0, seen * 1.6)
	if fmod(time, 2.6) < 0.5:
		tile("bg-rift-glitch", now("bg-rift-glitch", time), seen)
	draw_rect(Rect2(-spare, 0, WIDTH + spare * 2, HEIGHT), Color(0.02, 0.0, 0.05, maxf(dark - 0.86, 0.0) * 7.0))
