extends Control
## The ways between the guard's places, each a picture over the whole screen in two parts: the old
## place goes, and when all is covered (KINDS, first number) the finale changes what lies beneath;
## then it opens again over the new place. What breaks is a real picture of the screen a moment ago.
##   "eye": into his small place, drawn through the pupil; "bones": out of it, they break open;
##   "smash": he strikes the glass of the screen; "drop": the world turns on its side and falls;
##   "pupil": into the great eye, through it and down onto the floor of the hall.

const Meta := preload("res://game/meta.gd")
const Skins := preload("res://game/skins.gd")
## Seconds until all is covered, and from there to the end.
const KINDS := {"eye": [1.2, 0.6], "bones": [0.55, 0.8], "smash": [1.15, 0.75], "drop": [1.05, 0.6], "pupil": [1.55, 0.95]}
const NIGHT := Color("07050f")
const INK := Color("0b0816")
const MAGENTA := Color("ff4fb0")
const PALE := Color("ffd9f0")
const GREEN := Color("3fe07a")
const BONE := Color("e8dcc0")
const VIOLET := Color("8f7ad8")
## The landing in the hall: when the feet strike the floor, after the change.
const LANDS := 0.4
const SPOKES := 15
const RINGS: Array[float] = [0.0, 0.1, 0.24, 0.42, 0.66, 1.0, 1.45]

var kind := ""
var hero_id := "knight"
## Where the hero stands on the screen, for the landing; set by the finale all the time.
var hero_at := Vector2.ZERO
var time := 0.0
var _glass: Texture2D
## Pieces of the broken picture: [corners, middle, way to fly, spin, brightness].
var _shards: Array = []
var _hub := Vector2.ZERO
var _told: Dictionary = {}


static func covered(of: String) -> float:
	return KINDS[of][0]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func begin(of: String, hub := Vector2(0.5, 0.5)) -> void:
	kind = of
	time = 0.0
	_told.clear()
	_hub = size * hub
	_glass = null
	# One look at the screen: slow on a phone, so it is taken in the moment everything stops anyway.
	if DisplayServer.get_name() != "headless":
		var picture := get_viewport().get_texture().get_image()
		if picture:
			_glass = ImageTexture.create_from_image(picture)
	_cut()


## The picture in splinters round the place that was struck.
func _cut() -> void:
	_shards.clear()
	var far := size.length() * 0.62
	var dice := RandomNumberGenerator.new()
	dice.seed = 7 + kind.length()
	var net: Array = []
	for r in RINGS.size():
		var row: Array = []
		for s in SPOKES:
			var angle := TAU * (s + dice.randf_range(-0.28, 0.28) + (0.5 if r % 2 else 0.0)) / SPOKES
			row.append(_hub + Vector2.from_angle(angle) * far * RINGS[r] * dice.randf_range(0.84, 1.14))
		net.append(row)
	var whole := Rect2(Vector2.ZERO, size)
	for r in RINGS.size() - 1:
		for s in SPOKES:
			var t := (s + 1) % SPOKES
			var corners := PackedVector2Array([net[r][s], net[r + 1][s], net[r + 1][t], net[r][t]])
			for part: PackedVector2Array in ([PackedVector2Array([corners[0], corners[1], corners[2]]), PackedVector2Array([corners[0], corners[2], corners[3]])]):
				var cut := Geometry2D.intersect_polygons(part, PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))
				if cut.is_empty() or cut[0].size() < 3:
					continue
				var middle := Vector2.ZERO
				for corner: Vector2 in cut[0]:
					middle += corner / cut[0].size()
				if not whole.has_point(middle):
					continue
				var out := (middle - _hub).normalized()
				_shards.append([cut[0], middle, out * dice.randf_range(120, 420) + Vector2(0, dice.randf_range(-160, 30)), dice.randf_range(-6, 6), dice.randf_range(0.72, 1.0), dice.randf_range(0.0, 1.0)])


## True until it is over.
func step(delta: float) -> bool:
	time += delta
	_step_sounds()
	queue_redraw()
	return time < KINDS[kind][0] + KINDS[kind][1]


## Does something once, at its moment.
func _at(when: float, what: String, force := 0.0) -> void:
	if time >= when and not _told.has(when):
		_told[when] = true
		Sound.play(what)
		if force > 0 and Meta.setting("haptics"):
			Input.vibrate_handheld(int(force * 10.0))


func _step_sounds() -> void:
	match kind:
		"eye":
			_at(0.0, "riftopen")
			_at(0.36, "eyeopen")
			_at(0.75, "voidwind")
			_at(1.2, "realitytear")
		"bones":
			_at(0.0, "bonehand")
			_at(0.5, "bonebreak", 4)
			_at(0.55, "riftbreak")
		"smash":
			_at(0.0, "guardstrike", 4)
			_at(0.17, "guardslam", 3)
			_at(0.34, "guardslam", 5)
			_at(0.42, "realitytear")
			_at(1.0, "voidwind")
		"drop":
			_at(0.0, "riftbreak", 5)
			_at(0.3, "realitytear")
			_at(0.8, "voidwind")
		"pupil":
			_at(0.0, "riftopen")
			_at(0.5, "heartbeat")
			_at(0.75, "voidwind")
			_at(1.45, "riftbreak")
			_at(1.55 + LANDS, "guardslam", 6)


func _shaken(force: float) -> Vector2:
	return Vector2(randf_range(-force, force), randf_range(-force, force)) if Meta.setting("shake") else Vector2.ZERO


# --- pieces of a picture ---

func _full(color: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color)


## The screen as it was, whole.
func _draw_glass(at := Vector2.ZERO, tint := Color.WHITE) -> void:
	if _glass:
		draw_texture_rect(_glass, Rect2(at, size), false, tint)


## A picture of 480x270 over the whole screen, larger round a point of it.
func _picture(sprite: String, frame: int, large := 1.0, round_at := Vector2(240, 135), tint := Color.WHITE, onto := Vector2(-1, -1)) -> void:
	var base := size.y / 270.0
	if large * 480.0 * base < size.x:
		base = maxf(base, size.x / 480.0 / large)
	if not Meta.setting("shake"):
		# The white of an eye as large as the screen is spared for those who have turned the shaking off.
		tint = tint * Color(0.6, 0.6, 0.65)
	var s := base * large
	var middle := onto if onto.x >= 0 else size / 2.0 + (round_at - Vector2(240, 135)) * base
	draw_set_transform(middle - round_at * s, 0.0, Vector2(s, s))
	draw_texture(SpriteLibrary.frame(sprite, frame), Vector2.ZERO, tint)
	draw_set_transform(Vector2.ZERO)


## All splinters in one go: "place" gives for each [middle, turn, size, light]; size 0 leaves it out.
func _splinters(place: Callable) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var rims := PackedVector2Array()
	for i in _shards.size():
		var shard: Array = _shards[i]
		var to: Array = place.call(shard)
		if to[2] <= 0.01:
			continue
		var first := points.size()
		var corners: PackedVector2Array = shard[0]
		var light: float = to[3]
		var color := Color(light, light * 0.95, light, 1.0) if _glass else Color(0.16 * light, 0.1 * light, 0.24 * light)
		for corner in corners:
			points.append(to[0] + (corner - shard[1]).rotated(to[1]) * to[2])
			uvs.append(corner / size)
			colors.append(color)
		for n in range(1, corners.size() - 1):
			order.append_array([first, first + n, first + n + 1])
		for n in corners.size():
			rims.append(points[first + n])
			rims.append(points[first + (n + 1) % corners.size()])
	if order.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), _glass.get_rid() if _glass else RID())
	draw_multiline(rims, Color(1.0, 0.82, 0.95, 0.5), 1.0)


## Cracks that run out from the hub; "far" is how much of the way they have come.
func _cracks(far: float, color: Color, wide := 1.0) -> void:
	var reach := size.length() * 0.62 * far
	var lines := PackedVector2Array()
	for shard: Array in _shards:
		var corners: PackedVector2Array = shard[0]
		for n in corners.size():
			var a := corners[n]
			var b := corners[(n + 1) % corners.size()]
			if maxf(a.distance_to(_hub), b.distance_to(_hub)) < reach * (0.75 + 0.5 * float(shard[5])):
				lines.append(a)
				lines.append(b)
	if not lines.is_empty():
		draw_multiline(lines, color, wide)


## Everything but a hole in the shape of a pupil (a slit when "thin" is large), with a torn rim.
func _iris(at: Vector2, half: Vector2, color: Color, rim: Color, thin := 1.5) -> void:
	const PARTS := 40
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	var edge := PackedVector2Array()
	var far := size.length() * 1.5
	for i in PARTS:
		var angle := TAU * i / PARTS
		var way := Vector2(cos(angle), sin(angle))
		var torn := 1.0 + 0.05 * sin(i * 7.3 + time * 21.0) + (0.05 if i % 2 else -0.03)
		var near := at + Vector2(signf(way.x) * pow(absf(way.x), thin) * half.x, way.y * half.y) * torn
		points.append(near)
		points.append(near + way * far)
		colors.append(color)
		colors.append(color)
		edge.append(near)
		var a := i * 2
		var b := (i + 1) % PARTS * 2
		order.append_array([a, a + 1, b + 1, a, b + 1, b])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, points, colors)
	edge.append(edge[0])
	draw_polyline(edge, Color(rim, 0.55), 5.0)
	draw_polyline(edge, rim, 2.0)
	# Threads of the iris run away from the hole.
	for i in 64:
		var angle := TAU * (i + 0.5 * sin(i * 5.0)) / 64.0
		var way := Vector2(cos(angle), sin(angle))
		var near := at + Vector2(signf(way.x) * pow(absf(way.x), thin) * half.x, way.y * half.y)
		var from := near + way * (8.0 + fposmod(i * 37.0 + time * 260.0, 60.0))
		draw_line(from, from + way * (14.0 + i % 5 * 14.0), Color(rim, 0.25 + 0.1 * (i % 4)), 1.0 + i % 2)


func _pupil(at: Vector2, half: Vector2, color: Color) -> void:
	# Shut, or still no more than a point.
	if half.x < 1.0 or half.y < 1.0:
		return
	var points := PackedVector2Array()
	for i in 36:
		var way := Vector2.from_angle(TAU * i / 36.0)
		points.append(at + Vector2(signf(way.x) * pow(absf(way.x), 1.5) * half.x, way.y * half.y))
	draw_colored_polygon(points, color)


## An eye in the pupil of an eye, and so on: one flies through all of them.
func _tunnel(at: Vector2, share: float) -> void:
	var picture := SpriteLibrary.frame("scene-dim-return", 3) as HiTexture
	var sheet := picture.sheet.get_size()
	var on := fposmod(share * 3.0, 1.0)
	for n in 8:
		var near := pow(2.0, 2.4 - n + on)
		var light := clampf(near * 1.1 + 0.12, 0.0, 1.0)
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 32:
			var way := Vector2.from_angle(TAU * i / 32.0)
			points.append(at + (way * Vector2(190, 132) * size.y / 270.0 * near * 0.62).rotated((n - on) * 0.55))
			uvs.append((picture.source.position + (Vector2(241, 135) + way * Vector2(190, 132) - picture.placed.position) * picture.density) / sheet)
		draw_polygon(points, PackedColorArray([Color(light, light * 0.9, light)]), uvs, picture.sheet)
		points.append(points[0])
		draw_polyline(points, Color(INK, 0.8), 2.0 + near * 5.0)
	for i in 46:
		var way := Vector2.from_angle(i * 2.399)
		var near := fposmod(i * 0.137 + share * 2.6, 1.0)
		var from := size.length() * 0.6 * near * near
		draw_line(at + way * from, at + way * (from + 6.0 + 90.0 * near * near), Color(PALE if i % 4 == 0 else MAGENTA, near), 1.0 + near)


func _figure(pose: String, frame: int, at: Vector2, large: float, turn := 0.0, tint := Color.WHITE) -> void:
	var sprite := Skins.strip(hero_id, pose)
	var picture := SpriteLibrary.frame(sprite, clampi(frame, 0, int(SpriteLibrary.entry(sprite)["frames"]) - 1))
	draw_set_transform(at, turn, Vector2(large, large))
	draw_texture(picture, -picture.get_size() / 2.0, tint)
	draw_set_transform(Vector2.ZERO)


# --- the five ---

func _draw() -> void:
	match kind:
		"eye": _draw_eye()
		"bones": _draw_bones()
		"smash": _draw_smash()
		"drop": _draw_drop()
		"pupil": _draw_pupil()


## The screen comes apart in stripes, an eye looks out of them, and all is drawn into its pupil.
func _draw_eye() -> void:
	var middle := size / 2.0
	if time < 1.2:
		var pull := clampf((time - 0.3) / 0.75, 0.0, 1.0)
		if time < 0.32:
			_draw_glass(_shaken(3.0))
			draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, time))
			_picture("fx-mode-switch", mini(int(time / 0.08), 3))
			return
		_full(NIGHT)
		# It opens with a jerk, looks, and comes nearer faster and faster.
		var near := 1.0 + 0.1 * maxf(0.0, 1.0 - (time - 0.32) * 7.0) + pow(maxf(time - 0.62, 0.0) / 0.58, 3.0) * 9.0
		var glance := Vector2(sin(time * 31.0) * 3.0, 0) if time < 0.6 else Vector2.ZERO
		_picture("fx-mode-switch", 4, near, Vector2(240, 135), Color.WHITE, middle + glance + _shaken(1.5 + near))
		var base := size.y / 270.0
		var wide := clampf((time - 0.55) / 0.6, 0.0, 1.0)
		_pupil(middle + glance, Vector2(9.0 + 34.0 * wide, 34.0 + 14.0 * wide) * base * near, NIGHT)
		_splinters(func(shard: Array) -> Array:
			var late := clampf(pull * 1.5 - float(shard[5]) * 0.5, 0.0, 1.0)
			var from: Vector2 = shard[1] - middle
			return [middle + from.rotated(late * late * 2.6) * (1.0 - late * late), late * 5.0 * signf(shard[3]), 1.0 - late, 1.0 - 0.5 * late] if late < 1.0 else [Vector2.ZERO, 0.0, 0.0, 0.0])
		if time > 0.8:
			var gone := (time - 0.8) / 0.4
			_figure("fall-hit", 1 + int(time * 12.0) % 4, middle + Vector2(sin(time * 9.0) * 26.0, 40.0) * (1.0 - gone), base * 2.2 * (1.0 - gone) + 0.05, time * 9.0)
		return
	# From inside: the slit opens over the small place.
	var share := (time - 1.2) / 0.6
	var open := pow(share, 1.7)
	_iris(middle, Vector2(size.x * 0.95 * open + 3.0, size.y * (0.18 + 0.95 * open)), Color(NIGHT, 1.0), GREEN)


## His small place cannot hold any more: the bones give way outwards, and the hall is behind them.
func _draw_bones() -> void:
	var base := size.y / 270.0
	if time < 0.55:
		var strain := time / 0.55
		_draw_glass(_shaken(1.0 + strain * 4.0))
		_cracks(strain * 1.1, Color(INK, 0.9), 3.0)
		_cracks(strain * 1.1, Color(BONE, 0.95), 1.0)
		# Light comes through from outside.
		for i in 14:
			var way := Vector2.from_angle(i * 2.399 + 0.4)
			var from := _hub + way * size.y * 0.16
			draw_line(from, from + way * size.y * 0.7 * strain * strain, Color(MAGENTA, 0.5 * strain), 1.0 + 5.0 * strain * float(i % 3))
		return
	var age := time - 0.55
	var left := 1.0 - age / 0.8
	_splinters(func(shard: Array) -> Array:
		var out: Vector2 = shard[1] - _hub
		return [shard[1] + out * age * 3.4 + (shard[2] as Vector2) * age + Vector2(0, 380.0 * age * age), shard[3] * age, 1.0 + age * 1.6 if left > 0.1 else left * 10.0, shard[4]])
	for i in 26:
		# The ribs themselves, torn out and turning.
		var way := Vector2.from_angle(i * 2.399)
		var at := _hub + way * (size.y * 0.3 + (320.0 + i % 5 * 90.0) * age) * Vector2(1.5, 1.0) + Vector2(0, 260.0 * age * age)
		var lie := Vector2.from_angle(way.angle() + age * (6.0 if i % 2 else -7.0)) * (13.0 + i % 4 * 6.0) * base
		var bend := lie.orthogonal() * 0.22
		var rib := PackedVector2Array([at - lie, at - lie * 0.4 + bend, at + lie * 0.4 + bend, at + lie])
		draw_polyline(rib, INK, 9.0 * base)
		draw_polyline(rib, VIOLET if i % 3 else BONE, 5.0 * base)
		draw_polyline(rib, Color("cbbcf2") if i % 3 else Color.WHITE, 1.5 * base)
	_ring(_hub, age / 0.5, BONE)


func _ring(at: Vector2, share: float, color: Color, flat := 0.5) -> void:
	if share <= 0 or share >= 1:
		return
	var points := PackedVector2Array()
	for i in 41:
		points.append(at + Vector2.from_angle(TAU * i / 40.0) * Vector2(1.0, flat) * size.x * 0.62 * sqrt(share) * (1.0 + 0.02 * sin(i * 5.0)))
	draw_polyline(points, Color(color, (1.0 - share) * 0.6), 9.0 * (1.0 - share) + 2.0)
	draw_polyline(points, Color(Color.WHITE, 1.0 - share), 2.0)


## Three blows on the glass of the screen; at the third it flies apart, and the hall with it.
func _draw_smash() -> void:
	var base := size.y / 270.0
	if time < 0.42:
		var blow := int(time / 0.17)
		var since := time - blow * 0.17
		_draw_glass(_shaken(maxf(6.0 - since * 40.0, 0.0) * base))
		var far: float = [0.3, 0.62, 1.2][mini(blow, 2)]
		_cracks(far, Color(INK, 0.8), 3.0)
		_cracks(far, PALE if since < 0.06 else Color(MAGENTA.lerp(PALE, 0.5), 0.9), 1.0)
		var hand := SpriteLibrary.frame("fx-ui-hand-hit", mini(blow, 2))
		var large := base * (1.5 + 0.55 * blow) * (1.0 + maxf(0.12 - since, 0.0))
		draw_set_transform(_hub + Vector2(0, 14.0 * base), 0.0, Vector2(large, large))
		draw_texture(hand, -hand.get_size() / 2.0)
		draw_set_transform(Vector2.ZERO)
		return
	var age := time - 0.42
	if time < 1.15:
		_full(NIGHT)
		# Behind the glass the hall itself goes over.
		var frame := 5 + mini(int(age * 6.0), 3)
		var large := 1.12 - age * 0.12
		_picture("scene-dim-smash", frame, large, Vector2(240, 135), Color.WHITE, size / 2.0 + _shaken(5.0 * base * (1.0 - age)))
		_picture(Skins.scene("scene-dim-smash", hero_id), frame, large, Vector2(240, 135), Color.WHITE, size / 2.0)
	_fly_apart(age, 1.3)
	if time > 1.0:
		# And at once it is on its way.
		_rush_lines(true, clampf(2.4 - (time - 1.0) * 3.0, 0.0, 1.0))


func _fly_apart(age: float, long: float) -> void:
	_splinters(func(shard: Array) -> Array:
		var held := float(shard[5]) * 0.06
		var since := maxf(age - held, 0.0)
		var left := clampf((long - age) / 0.25, 0.0, 1.0)
		return [shard[1] + (shard[2] as Vector2) * since * 1.5 + (shard[1] - _hub) * since * 0.9 + Vector2(0, 520.0 * since * since), shard[3] * since,
			(1.0 + since * (1.4 * float(shard[4]) - 0.5)) * left, shard[4]])


func _rush_lines(across: bool, strong: float) -> void:
	for i in 34:
		var near := 0.3 + 0.7 * fposmod(i * 0.377, 1.0)
		var long := (60.0 + i % 6 * 40.0) * near * 2.0
		var way := fposmod(i * 173.3 - time * 1900.0 * near, (size.x if across else size.y) + long * 2) - long
		var beside := fposmod(i * 97.7, size.y if across else size.x)
		var rect := Rect2(way, beside, long, near * 2.5) if across else Rect2(beside, way, near * 2.5, long)
		draw_rect(rect, Color(MAGENTA if i % 5 == 0 else Color("c9b8ff"), strong * near * 0.7))


## The picture tips over on its side, slides, tears, and down is somewhere else.
func _draw_drop() -> void:
	var middle := size / 2.0
	if time < 1.05:
		_full(NIGHT)
		if time > 0.5:
			var frame := 4 + mini(int((time - 0.5) * 6.0), 2)
			_picture("scene-dim-drop", frame, 1.25 - (time - 0.5) * 0.4)
			_picture(Skins.scene("scene-dim-drop", hero_id), frame, 1.25 - (time - 0.5) * 0.4)
	var turned := clampf((time - 0.08) / 0.55, 0.0, 1.0)
	turned = turned * turned * (3.0 - 2.0 * turned)
	var large := lerpf(1.0, size.x / size.y * 1.05, turned)
	if time < 0.5:
		if _glass:
			draw_set_transform(middle + _shaken(5.0), turned * PI / 2.0, Vector2(large, large))
			draw_texture_rect(_glass, Rect2(-middle, size), false)
			draw_set_transform(Vector2.ZERO)
		if turned > 0.2:
			_turned_cracks(turned, large)
	else:
		var age := time - 0.5
		_splinters(func(shard: Array) -> Array:
			var from: Vector2 = ((shard[1] - middle) * large).rotated(turned * PI / 2.0)
			var out := (shard[2] as Vector2).rotated(turned * PI / 2.0)
			# They stay behind above: it is the one who looks that falls.
			return [middle + from + out * age * 0.8 + Vector2(0, -900.0 * age * age * (0.6 + float(shard[5]))), turned * PI / 2.0 + shard[3] * age, large * clampf(3.0 - age * 2.6, 0.0, 1.0), shard[4]])
	if time > 0.4:
		_rush_lines(false, clampf(minf((time - 0.4) * 3.0, (1.65 - time) * 2.0), 0.0, 1.0))


func _turned_cracks(turned: float, large: float) -> void:
	draw_set_transform_matrix(Transform2D(turned * PI / 2.0, Vector2(large, large), 0.0, size / 2.0) * Transform2D(0.0, -size / 2.0))
	_cracks(turned * 1.2, Color(PALE, 0.8), 1.0)
	draw_set_transform(Vector2.ZERO)


## The eye takes the one who falls: iris, the dark of the pupil, a way through it, and the hall from
## above. The feet strike the floor so that it jumps.
func _draw_pupil() -> void:
	var base := size.y / 270.0
	if time < 1.55:
		_full(NIGHT)
		if time < 0.75:
			var share := time / 0.75
			var frame := 1 if time < 0.12 else 2
			var large := 1.0 + share * 0.25 + pow(share, 4.0) * 7.0
			var spot := Vector2(240, 158) if frame == 2 else Vector2(240, 188)
			var onto := (size / 2.0 + (spot - Vector2(240, 135)) * base).lerp(size / 2.0, share)
			_picture("scene-dim-return", frame, large, spot, Color.WHITE, onto + _shaken(2.0 + 4.0 * share))
			_pupil(onto, Vector2(14.0 + 26.0 * share, 50.0) * base * large, NIGHT)
			_figure("fall-hit", 1 + int(time * 14.0) % 4, onto + Vector2(sin(time * 7.0) * 40.0, -46.0) * base * (1.0 - share), base * (1.5 - share * 0.9), time * 8.0)
		else:
			var share := (time - 0.75) / 0.8
			_tunnel(size / 2.0, share)
			# The light at the far end is the hall.
			_pupil(size / 2.0, Vector2(0.18, 0.5) * size.y * pow(share, 3.0), Color("7a86c0"))
			_pupil(size / 2.0, Vector2(0.12, 0.4) * size.y * pow(share, 3.0), Color("cfd6ff"))
			_figure("fall-hit", 1 + int(time * 14.0) % 4, size / 2.0 + Vector2(cos(time * 8.0), sin(time * 8.0)) * 30.0 * base * (1.0 - share), base * (0.6 + 1.2 * share), time * 11.0)
		return
	var age := time - 1.55
	var to := hero_at
	if age < 0.34:
		var open := pow(age / 0.34, 1.5)
		_iris(size / 2.0, Vector2(size.x * open, size.y * (0.4 + 0.8 * open)), NIGHT, MAGENTA, 1.5)
	if age < LANDS:
		var share := age / LANDS
		var at := Vector2(to.x, lerpf(-60.0, to.y, share * share))
		for n in range(4, -1, -1):
			var trail := at - Vector2(0, n * 26.0 * share * base)
			_figure("fall", 1, trail + Vector2(0, -28.0 * base), base * 4.0 / 3.0, 0.0, Color(1, 1, 1, 1.0 if n == 0 else 0.3 - n * 0.05))
		draw_rect(Rect2(to + Vector2(-20.0, -4.0) * base * share, Vector2(40.0, 8.0) * base * share), Color(0, 0, 0, 0.35))
		return
	var since := age - LANDS
	_figure("fall-out", 2 + int(since * 11.0), to + Vector2(0, -28.0 * base), base * 4.0 / 3.0)
	_ring(to, since / 0.45, MAGENTA, 0.42)
	_ring(to, (since - 0.08) / 0.45, VIOLET, 0.42)
	for i in 22:
		# Splinters of the floor.
		var way := Vector2.from_angle(PI + PI * (i + 0.5) / 22.0)
		var at := to + way * Vector2(260, 330) * (0.4 + i % 5 * 0.2) * since * base * 0.6 + Vector2(0, 620.0 * since * since * base * 0.6)
		var wide := (5.0 - i % 3) * base * clampf(1.6 - since * 3.0, 0.0, 1.0)
		draw_rect(Rect2(at - Vector2(wide, wide) / 2.0, Vector2(wide, wide)), [Color("4a5478"), Color("6a78a0"), MAGENTA][i % 3])
