extends Node2D
## A warning on the floor: the shape fills, and when it is full it strikes. A "wave" runs
## outwards and bites whoever it passes; "suck" and "blow" only show which way the hero is dragged.
## The rest stay a while: pools, blades, rays, cover, the dark, ice and the closing edge of a room.

const TINT := Color(1.0, 0.22, 0.28)
## Half the thickness of the running ring.
const WAVE_HALF := 6.0
const DISC_REACH := 13.0
const DISC_SPIN := 1.1
const ROOM := Vector2(480, 288)
const CENTRE := Vector2(240, 135)
## A running wave does not reach into these circles; they are rolled for each volley.
const HAVEN := 34.0
## The floor inside the walls; nothing of a wave is drawn past it.
const FLOOR := Rect2(16, 16, 448, 256)
const CALM := Color(0.45, 1.0, 0.75)
const FONT := preload("res://game/controls.gd").FONT

## Whose warning it is, by name.
var by := ""
var havens: Array[Vector2] = []
var kind := "circle"
## Whose blow it is, so that the strike looks like theirs; "" for a plain one.
var style := ""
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
## Damage of the shapes that stay, taken again and again by whoever stands there.
var harm := 0.0
var sprite := ""
## How fast a "puddle" spreads, and how far.
var growth := 0.0
var widest := 0.0
## How fast a "beam" or "breath" turns once it is lit, and for how long.
var spin := 0.0
var life := 0.0
## A "curse" that punishes standing still rather than moving.
var still := false
## True once a filled shape has struck.
var struck := false
var _age := 0.0


## One place in each quarter of the floor, or four inside "within" of its middle
## when the room is closing in.
static func roll_havens(dice: RandomNumberGenerator, within := 0.0) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var turn := dice.randf() * TAU
	for i in 4:
		if within > 0:
			result.append(CENTRE + Vector2.from_angle(turn + TAU * i / 4) * (within - HAVEN - dice.randf_range(4.0, 14.0)))
		else:
			var quarter := Vector2(128 if i % 2 == 0 else 352, 80 if i < 2 else 196)
			result.append(quarter + Vector2(dice.randf_range(-60, 60), dice.randf_range(-28, 28)))
	return result


func sheltered(point: Vector2) -> bool:
	for haven in havens:
		if point.distance_to(haven) < HAVEN:
			return true
	return false


## Returns false once it is over.
func step(delta: float, hero: Node2D) -> bool:
	_age += delta
	queue_redraw()
	match kind:
		"suck", "blow", "prop", "cover":
			return _age < fill
		"dark":
			position = hero.position
			return _age < fill
		"puddle":
			radius = minf(radius + growth * delta, maxf(widest, radius))
			# It slows only while stood in; a harmful one burns as well.
			if hero.position.distance_to(position) < radius and not hero.dashing():
				if harm > 0:
					hero.hurt(harm, by)
				else:
					hero.mire()
			return _age < fill
		"chaser":
			position = position.move_toward(hero.position, speed * delta)
			if hero.position.distance_to(position) < radius * 0.7:
				hero.hurt(harm, by)
			return _age < fill
		"ice":
			hero.skate()
			return _age < fill
		"shrink":
			radius = maxf(radius - speed * delta, inner)
			if hero.position.distance_to(position) > radius:
				# Out of the ring health runs away all the time: the harm is a share of the whole a second.
				hero.burn(hero.max_hp * harm * delta, by)
				hero.mire()
			return _age < fill
		"curse":
			if _age < fill:
				# The word stays over the hero, wherever the camera is.
				position = hero.position
				return true
			var moving: bool = hero.velocity.length() > 8.0
			if moving != still:
				hero.hurt(damage, by)
			return false
		"beam", "breath":
			if _age < fill:
				return true
			direction = direction.rotated(spin * delta)
			if contains(hero.position):
				hero.hurt(damage, by)
			return _age < fill + life
		"disc":
			if hero.position.distance_to(disc_at()) < DISC_REACH:
				hero.hurt(damage, by)
			return true
		"wave":
			var reach := _age * speed
			if absf(hero.position.distance_to(position) - reach) < WAVE_HALF and not sheltered(hero.position):
				hero.hurt(damage, by)
			return reach < radius
	if _age < fill:
		return true
	struck = true
	if contains(hero.position):
		hero.hurt(damage, by)
	return false


## Where a circling blade is now.
func disc_at() -> Vector2:
	return position + Vector2.from_angle(turn + _age * DISC_SPIN) * radius


func contains(point: Vector2) -> bool:
	var offset := point - position
	match kind:
		"ring":
			return offset.length() <= radius and offset.length() >= inner
		"cone", "breath":
			return offset.length() <= radius and absf(direction.angle_to(offset)) <= half
		"line", "beam":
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
			draw_texture_rect(_picture(5.0, "dec-pud-slime"), box, false)
			if harm > 0:
				draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(TINT, 0.35), 1.0)
		"prop", "cover":
			var picture := _picture(6.0)
			draw_texture(picture, Vector2(-picture.get_width() / 2.0, 8.0 - picture.get_height()))
		"chaser":
			var box := Rect2(-radius, -radius * 1.4, radius * 2, radius * 2)
			draw_arc(Vector2.ZERO, radius * 0.7, 0, TAU, 32, Color(TINT, 0.45), 1.0)
			draw_texture_rect(_picture(10.0), box, false, Color(1, 1, 1, 0.85))
		"dark":
			_annulus(radius, radius + 30, Color(0.02, 0.0, 0.05, 0.45))
			_annulus(radius + 30, radius + 700, Color(0.02, 0.0, 0.05, 0.78))
		"ice":
			draw_rect(Rect2(-CENTRE, ROOM), Color(0.55, 0.85, 1.0, 0.17))
			for i in 14:
				var at := Vector2(30 + (i * 137) % 420, 30 + (i * 89) % 210) - CENTRE
				draw_texture(SpriteLibrary.frame("dec-pud-ice", 0), at - Vector2(14, 6), Color(1, 1, 1, 0.7))
		"shrink":
			var tint := Color(0.2, 0.55, 0.95, 0.4) if sprite == "water" else Color(0.22, 0.05, 0.35, 0.65)
			_annulus(radius, radius + 600, tint)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color(tint.lightened(0.5), 0.95), 2.0)
		"curse":
			var tint := Color(1.0, 0.55, 0.1) if still else Color(0.25, 0.6, 1.0)
			draw_rect(Rect2(-position, ROOM), Color(tint, 0.1 + 0.22 * done))
			var word := "MOVE!" if still else "STOP!"
			draw_string_outline(FONT, Vector2(-60, -40), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 24, 5, Color("0b0816"))
			draw_string(FONT, Vector2(-60, -40), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 24, tint.lightened(0.35))
		"blow":
			for i in 3:
				var at := fmod(_age * 1.6 + i / 3.0, 1.0)
				draw_arc(Vector2.ZERO, 16.0 + (radius - 16.0) * at, 0, TAU, 48, Color(1.0, 0.8, 0.6, 0.8 * (1.0 - at) + 0.1), 2.0)
		"breath":
			if _age < fill:
				draw_colored_polygon(_slice(radius), faint)
				draw_colored_polygon(_slice(maxf(radius * done, 2.0)), full)
			else:
				# The flame shoots out, rages, and thins at the end; the faint cone is what bites.
				draw_colored_polygon(_slice(radius), faint)
				var lit := _age - fill
				var frame := int(lit * 12.0) if lit < 0.17 else 5 if life - lit < 0.12 else 2 + int(lit * 12.0) % 3
				var tall := radius * 0.5
				draw_set_transform(Vector2.ZERO, direction.angle())
				draw_texture_rect(SpriteLibrary.frame("fx-breath-fire", frame), Rect2(0, -tall / 2, radius, tall), false)
		"beam":
			if sprite != "":
				var eye := _picture(6.0)
				draw_texture(eye, -eye.get_size() / 2)
			draw_set_transform(Vector2.ZERO, direction.angle())
			if _age < fill:
				draw_rect(Rect2(0, -width / 2, length, width), faint)
				draw_rect(Rect2(0, -width / 2 * done, length, width * done), full)
				draw_rect(Rect2(0, -width / 2, length, width), edge, false, 1.0)
			else:
				var segment := SpriteLibrary.frame("fx-beam-mech" if style == "mech" else "fx-beam-eye", int(_age * 12.0) % 4)
				for i in ceili(length / 16.0):
					draw_texture_rect(segment, Rect2(i * 16.0, -width / 2, 16.0, width), false)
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
			# A thin band for the reach of the bite, the drawn crest running along it.
			_band(reach - WAVE_HALF, reach + WAVE_HALF, Color(TINT, 0.3))
			var crest := SpriteLibrary.frame("fx-wave-seg", int(_age * 12.0) % 4)
			var pieces := maxi(int(TAU * reach / 14.0), 6)
			for i in pieces:
				var angle := TAU * i / pieces
				if not _open(position + Vector2.from_angle(angle) * reach):
					continue
				draw_set_transform(Vector2.from_angle(angle) * reach, angle)
				draw_texture(crest, Vector2(-8, -8), Color(1.0, 0.75, 0.65))
			draw_set_transform(Vector2.ZERO)
			_havens()
		"suck":
			for i in 3:
				var at := 1.0 - fmod(_age * 1.6 + i / 3.0, 1.0)
				draw_arc(Vector2.ZERO, 16.0 + (radius - 16.0) * at, 0, TAU, 48, Color(0.75, 0.6, 1.0, 0.7 * (1.0 - at) + 0.2), 2.0)


## A band around the source of a wave with the corners of the room cut out of it.
func _band(near: float, far: float, color: Color) -> void:
	near = maxf(near, 0.0)
	var bites: Array[PackedVector2Array] = []
	for corner in havens:
		var bite := PackedVector2Array()
		for i in 24:
			bite.append(corner - position + Vector2.from_angle(TAU * i / 24) * HAVEN)
		bites.append(bite)
	var floor_edge := PackedVector2Array()
	for point in [FLOOR.position, Vector2(FLOOR.end.x, FLOOR.position.y), FLOOR.end, Vector2(FLOOR.position.x, FLOOR.end.y)]:
		floor_edge.append(point - position)
	for i in 64:
		var from := Vector2.from_angle(TAU * i / 64)
		var to := Vector2.from_angle(TAU * (i + 1) / 64)
		var pieces: Array = Geometry2D.intersect_polygons(PackedVector2Array([from * near, from * far, to * far, to * near]), floor_edge)
		for bite in bites:
			var left: Array = []
			for piece: PackedVector2Array in pieces:
				left.append_array(Geometry2D.clip_polygons(piece, bite))
			pieces = left
		for piece: PackedVector2Array in pieces:
			# Slivers have no area to triangulate.
			if not Geometry2D.triangulate_polygon(piece).is_empty():
				draw_colored_polygon(piece, color)


func _open(point: Vector2) -> bool:
	return FLOOR.has_point(point) and not sheltered(point)


## Marks the safe places while there is something to hide from.
func _havens() -> void:
	for haven in havens:
		draw_circle(haven - position, HAVEN - 2, Color(CALM, 0.2))
		draw_arc(haven - position, HAVEN - 2, 0, TAU, 32, Color(CALM, 0.85), 1.0)


## A wide band drawn piece by piece: a thick arc breaks up at these sizes.
func _annulus(near: float, far: float, color: Color) -> void:
	for i in 48:
		var from := Vector2.from_angle(TAU * i / 48)
		var to := Vector2.from_angle(TAU * (i + 1) / 48)
		draw_colored_polygon(PackedVector2Array([from * near, from * far, to * far, to * near]), color)


func _picture(fps: float, otherwise := "") -> Texture2D:
	var id := sprite if sprite != "" else otherwise
	return SpriteLibrary.frame(id, int(_age * fps) % maxi(int(SpriteLibrary.entry(id)["frames"]), 1))


func _slice(reach: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 13:
		points.append(direction.rotated(lerpf(-half, half, i / 12.0)) * reach)
	return points
