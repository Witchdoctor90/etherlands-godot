extends Node2D
## A warning on the floor: the shape fills, and when it is full it strikes. A "wave" runs
## outwards and bites whoever it passes; "suck" only shows that something is pulling.

const TINT := Color(1.0, 0.22, 0.28)
## Half the thickness of the running ring.
const WAVE_HALF := 6.0
const DISC_REACH := 13.0
const DISC_SPIN := 1.1

var kind := "circle"
var radius := 30.0
## The safe middle of a "ring".
var inner := 0.0
var direction := Vector2.RIGHT
var length := 200.0
var width := 24.0
## Half the opening of a "cone", in radians.
var half := 0.5
var fill := 0.9
var damage := 10.0
var speed := 110.0
## Where on its circle a "disc" starts, in radians.
var turn := 0.0
## True once a filled shape has struck.
var struck := false
var _age := 0.0


## Returns false once it is over.
func step(delta: float, hero: Node2D) -> bool:
	_age += delta
	queue_redraw()
	match kind:
		"suck":
			return _age < fill
		"puddle":
			# It slows only while stood in.
			if hero.position.distance_to(position) < radius and not hero.dashing():
				hero.mire()
			return _age < fill
		"disc":
			if hero.position.distance_to(disc_at()) < DISC_REACH:
				hero.hurt(damage)
			return true
		"wave":
			var reach := _age * speed
			if absf(hero.position.distance_to(position) - reach) < WAVE_HALF:
				hero.hurt(damage)
			return reach < radius
	if _age < fill:
		return true
	struck = true
	if contains(hero.position):
		hero.hurt(damage)
	return false


## Where a circling blade is now.
func disc_at() -> Vector2:
	return position + Vector2.from_angle(turn + _age * DISC_SPIN) * radius


func contains(point: Vector2) -> bool:
	var offset := point - position
	match kind:
		"ring":
			return offset.length() <= radius and offset.length() >= inner
		"cone":
			return offset.length() <= radius and absf(direction.angle_to(offset)) <= half
		"line":
			var along := offset.dot(direction)
			return along >= 0 and along <= length and absf(offset.dot(direction.orthogonal())) <= width / 2
	return offset.length() <= radius


func _draw() -> void:
	var done := clampf(_age / fill, 0.0, 1.0)
	var faint := Color(TINT, 0.16)
	var full := Color(TINT, 0.34)
	var edge := Color(TINT, 0.9)
	match kind:
		"puddle":
			var box := Rect2(-radius, -radius * 0.6, radius * 2, radius * 1.2)
			draw_texture_rect(SpriteLibrary.frame("dec-pud-slime", int(_age * 5) % 4), box, false)
		"disc":
			var offset := disc_at() - position
			draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(TINT, 0.14), 2.0)
			draw_texture(SpriteLibrary.frame("boss-knight-whirl", int(_age * 12) % 4), offset - Vector2(11, 11))
		"circle":
			var frames := int(SpriteLibrary.entry("fx-tell-circle")["frames"])
			var box := Rect2(-radius, -radius, radius * 2, radius * 2)
			draw_texture_rect(SpriteLibrary.frame("fx-tell-circle", mini(int(done * frames), frames - 1)), box, false, Color(TINT.lightened(0.15), 0.9))
		"ring":
			var span := radius - inner
			draw_arc(Vector2.ZERO, inner + span / 2, 0, TAU, 48, faint, span)
			draw_arc(Vector2.ZERO, inner + span * done / 2, 0, TAU, 48, full, maxf(span * done, 1.0))
			draw_arc(Vector2.ZERO, inner, 0, TAU, 48, edge, 1.0)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, edge, 1.0)
		"cone":
			draw_colored_polygon(_slice(radius), faint)
			draw_colored_polygon(_slice(maxf(radius * done, 2.0)), full)
			var rim := _slice(radius)
			rim.append(Vector2.ZERO)
			draw_polyline(rim, edge, 1.0)
		"line":
			draw_set_transform(Vector2.ZERO, direction.angle())
			draw_rect(Rect2(0, -width / 2, length, width), faint)
			draw_rect(Rect2(0, -width / 2 * done, length, width * done), full)
			draw_rect(Rect2(0, -width / 2, length, width), edge, false, 1.0)
		"wave":
			var reach := _age * speed
			draw_arc(Vector2.ZERO, reach, 0, TAU, 64, Color(TINT, 0.45), WAVE_HALF * 2)
			draw_arc(Vector2.ZERO, reach + WAVE_HALF, 0, TAU, 64, Color(1.0, 0.75, 0.6, 0.95), 2.0)
		"suck":
			for i in 3:
				var at := 1.0 - fmod(_age * 1.6 + i / 3.0, 1.0)
				draw_arc(Vector2.ZERO, 16.0 + (radius - 16.0) * at, 0, TAU, 48, Color(0.75, 0.6, 1.0, 0.7 * (1.0 - at) + 0.2), 2.0)


func _slice(reach: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 13:
		points.append(direction.rotated(lerpf(-half, half, i / 12.0)) * reach)
	return points
