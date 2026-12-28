extends Node2D
## The hall of a great spirit: one stone on every side, a tall wall of coloured glass, a runner from
## the door to a stepped dais, two rows of pillars, and all its light in the colour of the spirit.
## It lies over the floor of a room; what stands goes to the run's sorted layer.

const Room := preload("res://game/room.gd")
const TINT := preload("res://game/tint.gdshader")
## Its pictures are drawn half as large again, all of them alike.
const SCALE := 1.5
const FOOT := 64.0
const DAIS := Vector2(240, 180)
const REACH := Vector2(112, 50)
const STONE := Color("231b40")
const JOINT := Color("171229")
const FLECK := Color("34295f")
const TRIM := Color("4b3f82")
const EDGE := Color("0b0816")
const GOLD := Color("d9a23b")
## Spirit -> the dark and the bright of its light, and what stands along its walls, back to front.
const LOOKS := {
	"orb": ["0c4a6e", "27d3f5", ["void-u-orb", "void-prop-shard", "pr-crystal-1"]],
	"oracle": ["1b3f9a", "5aa6ff", ["library-u-globe", "library-prop-candelabra", "library-prop-bookpile"]],
	"phoenix": ["8a2410", "ff9a2e", ["lava-prop-brazier", "lava-prop-obsidian", "lava-u-magma"]],
	"seraph": ["8a5a12", "ffe07a", ["pr-statue-angel", "uni-prop-candelabra", "pr-statue-angel"]],
	"cat": ["7a1660", "ff5ec8", ["pr-statue-gargoyle", "hoard-u-jewels", "hoard-prop-coins"]],
	"tree": ["14603a", "5df08a", ["garden-prop-tree", "garden-prop-flowers", "garden-prop-bush"]],
}
const GLYPHS := ["eye", "star", "spiral", "moon", "flame", "leaf"]

var spirit := "orb"
var doors: Array = []
var _bright := Color.WHITE
var _deep := Color.BLACK
var _paint: ShaderMaterial


## The floor and the walls under it, in the terms of a biome. Nothing of the place outside comes in.
static func ground(biome: Dictionary) -> Dictionary:
	return biome.merged({"id": "void", "floor": "void-floor-5", "variants": "void-floor-0|void-floor-1", "accent": "",
		"walls": "void-wall-0", "torch": "", "props": "", "unique": "", "decals": "", "hang": "", "liquid": "", "dim": 0.8}, true)


func build(run: Node, room: Node2D, who: String) -> void:
	spirit = who
	doors = room.doors
	room.rise = 32.0
	var look: Array = LOOKS[spirit]
	_deep = Color(look[0])
	_bright = Color(look[1])
	_paint = ShaderMaterial.new()
	_paint.shader = TINT
	_paint.set_shader_parameter("deep", _deep)
	_paint.set_shader_parameter("bright", _bright)
	# The wall at the back is as thick as it is tall; a door in it stands at the end of a short passage.
	var through := Vector2i.UP in doors
	for x in range(1, Room.COLUMNS - 1):
		for y in range(1, 4):
			if not (through and x in range(13, 17)):
				room.block(Vector2i(x, y))
	for left: float in [24.0, 168.0, 312.0]:
		_hang("sanc-wall", Vector2(left + 72, FOOT - 42))
	for side: float in [-1.0, 1.0]:
		_hang("sanc-veil", Vector2(240 + side * 193, FOOT - 42))
	var front := Node2D.new()
	front.draw.connect(_draw_front.bind(front))
	add_child(front)
	for left: float in [120.0, 360.0]:
		_hang("sanc-rays", Vector2(left, FOOT + 34), 2.0).modulate.a = 0.55
	_hang("sanc-floor-" + spirit, DAIS)
	for i in GLYPHS.size():
		_hang("sanc-glyph-" + GLYPHS[i], (DAIS + Vector2.from_angle(TAU * (i + 0.5) / 6) * Vector2(140, 74)).round()).modulate.a = 0.75
	# The aura breathes round the spirit, seen through, so that the spirit stands out of its own light.
	var aura := _hang("sanc-aura-" + spirit, DAIS + Vector2(0, -42), 2.0)
	aura.material = null
	aura.modulate.a = 0.6
	var breath := aura.create_tween().set_loops()
	breath.tween_property(aura, "scale", Vector2.ONE * 2.3, 1.3).set_trans(Tween.TRANS_SINE)
	breath.tween_property(aura, "scale", Vector2.ONE * 2.0, 1.3).set_trans(Tween.TRANS_SINE)
	var things: Array = look[2]
	for side: int in [-1, 1]:
		var crossed := Vector2i(side, 0) in doors
		var x := 240 + side * 152
		for y: int in [112, 176, 240]:
			# None stands in the way of a door.
			if y == 176 and crossed:
				continue
			_stand(run, "sanc-pillar", Vector2(x, y), SCALE)
			room.block(Vector2i(x / 16, y / 16 - 1))
			run.lights.lamp(Vector2(x, y - 68), 46.0, _bright, 0.3)
		for spot: Array in [[Vector2(116, 128), 0.34], [Vector2(74, 246), 0.3]]:
			_stand(run, "sanc-brazier", Vector2(240 + side * spot[0].x, spot[0].y), SCALE)
			run.lights.lamp(Vector2(240 + side * spot[0].x, spot[0].y - 24), 44.0, _bright, spot[1])
		for i in things.size():
			_stand(run, things[i], Vector2(240 + side * 194, [100, 196, 250][i]), SCALE)
		for spot: Vector2 in [Vector2(92, 222), Vector2(112, 206)]:
			_stand(run, "pr-candles", DAIS + Vector2(side * spot.x, spot.y - DAIS.y), 1.0)
	run.lights.lamp(DAIS + Vector2(0, -20), 130.0, _bright, 0.3)
	queue_redraw()


## A flat picture of the hall, behind everyone.
func _hang(id: String, where: Vector2, size := SCALE) -> AnimatedSprite2D:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": id})
	node.position = where
	node.scale = Vector2.ONE * size
	if not id.begins_with("sanc-floor"):
		node.material = _paint
	node.play(&"idle")
	add_child(node)
	return node


## A thing that stands with its foot at a point, so that the hero passes behind and before it.
func _stand(run: Node, id: String, foot: Vector2, size: float) -> void:
	var node: AnimatedSprite2D = run._sprite(id, foot)
	node.offset = Vector2(0, -float(SpriteLibrary.entry(id)["height"]) / 2)
	node.scale = Vector2.ONE * size
	if id.begins_with("sanc-") or id.begins_with("pr-candles"):
		node.material = _paint


func _is_door(cell: Vector2i) -> bool:
	return doors.any(func(way: Vector2i) -> bool: return cell in Room.DOORS[way])


func _draw() -> void:
	var size := Room.SIZE
	# An inlaid line follows the walls.
	for line: Array in [[14.0, TRIM.darkened(0.35)], [18.0, _deep.darkened(0.2)]]:
		var frame := Rect2(16 + line[0], FOOT + line[0] - 4, size.x - 32 - line[0] * 2, size.y - 12 - FOOT - line[0] * 2)
		draw_rect(frame, line[1], false, 1.0)
	# The light of the windows lies on the floor.
	for i in 9:
		var x := 48.5 + 48.0 * i
		draw_colored_polygon(PackedVector2Array([Vector2(x - 12, FOOT), Vector2(x + 12, FOOT), Vector2(x + 44, FOOT + 62), Vector2(x + 12, FOOT + 62)]), Color(_bright, 0.07))
	for way: Vector2i in doors:
		_runner(way)
	# Two steps and the top of the dais.
	_disc(DAIS + Vector2(4, 12), REACH + Vector2(14, 8), Color(0, 0, 0, 0.35))
	for step: Array in [[8.0, 0.0, STONE.lightened(0.04)], [0.0, 6.0, FLECK]]:
		var reach := REACH + Vector2(step[0], step[0] * 0.6)
		var at := DAIS + Vector2(0, 6 - step[1])
		_disc(at + Vector2(0, 6), reach, EDGE)
		_disc(at + Vector2(0, 5), reach, JOINT)
		_disc(at, reach, TRIM)
		_disc(at, reach - Vector2(2, 2), step[2])
	_disc(DAIS, REACH - Vector2(9, 6), _deep.darkened(0.25))
	_disc(DAIS, REACH - Vector2(11, 7), STONE)
	# The lower wall and the two at the sides are of the same stone as the great one.
	_bricks(Rect2(0, FOOT - 96, 24, 96))
	_bricks(Rect2(size.x - 24, FOOT - 96, 24, 96))
	_bricks(Rect2(24, FOOT - 96, size.x - 48, 13))
	for y in range(4, Room.ROWS - 1):
		for x: int in [0, Room.COLUMNS - 1]:
			if not _is_door(Vector2i(x, y)):
				_bricks(Rect2(x * 16, y * 16, 16, 16))
				draw_rect(Rect2(15 if x == 0 else x * 16, y * 16, 1, 16), TRIM)
	for x in Room.COLUMNS:
		if not _is_door(Vector2i(x, Room.ROWS - 1)):
			_bricks(Rect2(x * 16, size.y - 16, 16, 16))
			draw_rect(Rect2(x * 16, size.y - 16, 16, 2), TRIM)
	# A jamb on both sides of every door.
	for way: Vector2i in doors:
		if way == Vector2i.UP:
			continue
		var cells: Array = Room.DOORS[way]
		var box := Rect2(Vector2(cells[0]) * 16, Vector2.ZERO).expand(Vector2(cells[1] + Vector2i.ONE) * 16)
		for end: Rect2 in ([Rect2(box.position - Vector2(4, 0), Vector2(4, 16)), Rect2(box.end - Vector2(0, 16), Vector2(4, 16))] if way.x == 0
				else [Rect2(box.position - Vector2(0, 4), Vector2(16, 4)), Rect2(box.end - Vector2(16, 0), Vector2(16, 4))]):
			draw_rect(end, TRIM)
			draw_rect(end.grow(-1), _deep)


## What hangs before the great wall: a shadow at its foot, and the passage of a door in it.
func _draw_front(front: Node2D) -> void:
	front.draw_rect(Rect2(16, FOOT, Room.SIZE.x - 32, 5), Color(0, 0, 0, 0.4))
	if not Vector2i.UP in doors:
		return
	var way := Rect2(208, -32, 64, FOOT + 32)
	front.draw_rect(way.grow_individual(5, 0, 5, 0), EDGE)
	front.draw_rect(way.grow_individual(4, 0, 4, 0), TRIM)
	front.draw_rect(way.grow_individual(2, 0, 2, 0), _deep)
	front.draw_rect(way, JOINT)
	for y in range(0, int(FOOT), 16):
		for x in range(208, 272, 16):
			front.draw_texture(SpriteLibrary.frame("void-floor-5"), Vector2(x, y), Color(0.7, 0.7, 0.8))
	front.draw_rect(Rect2(224, 0, 32, FOOT + 5), _deep.darkened(0.45))
	for x: float in [225.0, 253.0]:
		front.draw_rect(Rect2(x, 0, 2, FOOT + 5), GOLD.darkened(0.25))


## The cloth from a door to the dais.
func _runner(way: Vector2i) -> void:
	var from := Room.SIZE / 2 + Vector2(way) * (Room.SIZE / 2 - Vector2(16, 16))
	var length := absf((DAIS - from).dot(Vector2(way)))
	var flat := way.x != 0
	for i in int(length):
		var at := from - Vector2(way) * i
		var across := func(start: float, wide: float, color: Color) -> void:
			draw_rect(Rect2(at + (Vector2(0, start) if flat else Vector2(start, 0)), Vector2(1, wide) if flat else Vector2(wide, 1)), color)
		across.call(-17, 34, EDGE)
		across.call(-16, 32, _deep.darkened(0.45))
		across.call(-15, 2, GOLD.darkened(0.25))
		across.call(13, 2, GOLD.darkened(0.25))
		# A row of diamonds down the middle.
		var half := 5 - absi(i % 16 - 8)
		if half > 0:
			across.call(-half, half * 2, _deep.lightened(0.12))


## An ellipse in whole pixels.
func _disc(centre: Vector2, reach: Vector2, color: Color) -> void:
	for y in range(-int(reach.y), int(reach.y) + 1):
		var half := roundf(reach.x * sqrt(1.0 - pow(y / (reach.y + 0.5), 2)))
		draw_rect(Rect2(centre.x - half, centre.y + y, half * 2, 1), color)


## The masonry of the glass wall, continued over any place.
func _bricks(area: Rect2) -> void:
	draw_rect(area, STONE)
	var row := floori(area.position.y / 9.0)
	while row * 9 < area.end.y:
		var top := row * 9.0
		var line := Rect2(area.position.x, top, area.size.x, 1.5).intersection(area)
		if line.has_area():
			draw_rect(line, JOINT)
		var x := floorf(area.position.x / 15.0) * 15.0 + (7.5 if row % 2 else 0.0)
		while x < area.end.x:
			for piece: Array in [[Rect2(x, top, 1.5, 9), JOINT], [Rect2(x + 5, top + 4, 1.5, 1.5), FLECK]]:
				var cut: Rect2 = piece[0].intersection(area)
				if cut.has_area():
					draw_rect(cut, piece[1])
			x += 15.0
		row += 1
