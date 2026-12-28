extends Node2D
## Light on the floor and motes in the air of a room, all drawn by adding colour.
## Fixed lamps are told once per room; the hero, shots and lava are read every frame.

const Meta := preload("res://game/meta.gd")
const Room := preload("res://game/room.gd")
const Reactions := preload("res://game/reactions.gd")

## The colour of each biome's flames.
const FLAMES := {"cave": Color("ffb45a"), "dungeon": Color("ffb45a"), "garden": Color("ffd27a"), "mines": Color("ffc46b"),
	"graveyard": Color("8fd0ff"), "swamp": Color("9dff8a"), "desert": Color("ffb45a"), "ice": Color("9fe8ff"),
	"library": Color("ffd9a0"), "lava": Color("ff7a2f"), "tech": Color("4fe8ff"), "fungal": Color("e08bff"),
	"hoard": Color("ffd24a"), "sunken": Color("5fd8d0"), "void": Color("a47bff")}
## What drifts in the air: colour, how many, and where it goes (world units a second).
const MOTES := {"cave": [Color("8a7f9e"), 18, Vector2(2, 3)], "dungeon": [Color("c9a06a"), 18, Vector2(2, -3)],
	"garden": [Color("d8ff8a"), 16, Vector2(3, -4)], "mines": [Color("d9b06a"), 18, Vector2(1, 4)],
	"graveyard": [Color("a8d8ff"), 16, Vector2(-3, -5)], "swamp": [Color("b8ff6a"), 26, Vector2(1, -2)],
	"desert": [Color("ffd79a"), 20, Vector2(14, 1)], "ice": [Color("d8f8ff"), 14, Vector2(3, 6)],
	"library": [Color("ffe2b0"), 18, Vector2(1, -2)], "lava": [Color("ff8a3a"), 30, Vector2(3, -18)],
	"tech": [Color("58f0ff"), 18, Vector2(0, -12)], "fungal": [Color("f08bff"), 26, Vector2(2, -6)],
	"hoard": [Color("ffe45e"), 22, Vector2(0, -3)], "sunken": [Color("8ff0e0"), 18, Vector2(1, -10)],
	"void": [Color("b48bff"), 28, Vector2(-4, -3)]}
## How long a flash of a blast or a strike lights the floor.
const FLASH := 0.3

## The run whose hero, shots and pits are lit; null in the hall.
var run: Node
var _lamps: Array = []
var _flashes: Array = []
var _biome := "dungeon"
var _motes := Node2D.new()
var _outside := Node2D.new()
var _time := 0.0
var _glow: GradientTexture2D


func _init() -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = fade
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Over the floor, under everything that stands on it.
	z_index = -1
	_motes.material = add
	_motes.z_as_relative = false
	_motes.z_index = 15
	_motes.draw.connect(_draw_motes)
	add_child(_motes)
	# No light goes through the walls.
	_outside.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_outside.draw.connect(_draw_outside)
	add_child(_outside)


## Forgets the lamps of the room before.
func begin(biome: String) -> void:
	_biome = biome
	_lamps.clear()
	_flashes.clear()


func lamp(at: Vector2, radius: float, color: Color, strength := 0.3) -> void:
	_lamps.append([at, radius, color, strength])


func flame() -> Color:
	return FLAMES.get(_biome, Color("ffb45a"))


## A short burst of light where something blows up or strikes.
func flash(at: Vector2, color: Color, radius := 44.0) -> void:
	_flashes.append([at, radius, color, _time])


func _process(delta: float) -> void:
	_time += delta
	visible = int(Meta.setting("quality")) > 0
	if visible:
		queue_redraw()
		_motes.queue_redraw()
		_outside.queue_redraw()


func _light(at: Vector2, radius: float, color: Color, strength: float) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2(radius, radius * 0.8), Vector2(radius * 2, radius * 1.6)), false, Color(color, strength))


func _draw() -> void:
	for i in _lamps.size():
		var lamp_at: Array = _lamps[i]
		# Flames breathe, each to its own beat.
		var beat := 1.0 + 0.07 * sin(_time * 7.0 + i * 2.3) + 0.04 * sin(_time * 13.0 + i)
		_light(lamp_at[0], lamp_at[1] * beat, lamp_at[2], lamp_at[3])
	_flashes = _flashes.filter(func(burst: Array) -> bool: return _time - burst[3] < FLASH)
	for burst: Array in _flashes:
		var left: float = 1.0 - (_time - burst[3]) / FLASH
		_light(burst[0], burst[1], burst[2], 0.55 * left)
	if not run:
		return
	_draw_hero(run._hero.position, run._hero.glow_colour())
	for shot in run._shots:
		_light(shot.position, 17.0, Reactions.ELEMENT_COLORS.get(shot.element, Color("ffd27a")), 0.32)
	for shot in run._enemy_shots:
		_light(shot.position, 14.0, Color("ff5c6c"), 0.34)
	for cell: Vector2i in run._room.pits:
		if run._room.molten:
			_light((Vector2(cell) + Vector2(0.5, 0.5)) * Room.TILE, 24.0 + 2.0 * sin(_time * 3.0 + cell.x), Color("ff6a1f"), 0.2)


## Warm light round the hero, a pool of the aura's colour and a ring of runes turning at the feet.
func _draw_hero(at: Vector2, color: Color) -> void:
	var breath := 0.5 + 0.5 * sin(_time * 2.6)
	_light(at + Vector2(0, -4), 52.0, Color("ffe9c8"), 0.1)
	_light(at + Vector2(0, -1), 24.0 + 3.0 * breath, color, 0.3 + 0.1 * breath)
	for i in 4:
		_ring(at, 13.0, _time * 1.4 + i * TAU / 4.0, 0.8, Color(color, 0.55))
	for i in 3:
		_ring(at, 9.0, -_time * 2.2 + i * TAU / 3.0, 0.5, Color(color, 0.3))


## An arc of an ellipse lying on the floor, in single pixels.
func _ring(centre: Vector2, radius: float, from: float, length: float, color: Color) -> void:
	for step in int(length * radius):
		var angle := from + step / radius
		draw_rect(Rect2((centre + Vector2(cos(angle) * radius, sin(angle) * radius * 0.45)).floor(), Vector2.ONE), color)


## Sparks that leave the hero and rise, each on its own round.
func _draw_sparks(at: Vector2, color: Color) -> void:
	for i in 9:
		var life := fposmod(_time * (0.7 + 0.06 * i) + i * 0.618, 1.0)
		var angle := i * 2.399 + floorf(_time * (0.7 + 0.06 * i) + i * 0.618)
		var spot := (at + Vector2(cos(angle) * 9.0 * (1.0 - 0.4 * life), sin(angle) * 3.0 - 20.0 * life)).floor()
		var fade := sin(life * PI)
		_motes.draw_rect(Rect2(spot, Vector2(1, 2 if life < 0.5 else 1)), Color(color.lightened(0.35), 0.9 * fade))
		_motes.draw_rect(Rect2(spot - Vector2.ONE, Vector2(3, 3)), Color(color, 0.18 * fade))


func _draw_outside() -> void:
	if not run or not is_instance_valid(run._room):
		return
	var far := 400.0
	var dark := RenderingServer.get_default_clear_color()
	var up: float = -run._room.rise
	for area: Rect2 in [Rect2(-far, up - far, Room.SIZE.x + far * 2, far), Rect2(-far, Room.SIZE.y, Room.SIZE.x + far * 2, far),
			Rect2(-far, up, far, Room.SIZE.y - up), Rect2(Room.SIZE.x, up, far, Room.SIZE.y - up)]:
		_outside.draw_rect(area, dark)


func _draw_motes() -> void:
	if run:
		_draw_sparks(run._hero.position, run._hero.glow_colour())
	var motes: Array = MOTES.get(_biome, [])
	if motes.is_empty():
		return
	var size: Vector2 = Room.SIZE
	for i in int(motes[1]):
		# Places follow from the number alone: nothing to store, nothing to spawn.
		var home := Vector2(fposmod(i * 137.51, size.x), fposmod(i * 89.33, size.y))
		var pace := 0.6 + fposmod(i * 0.37, 0.8)
		var at: Vector2 = home + motes[2] * _time * pace + Vector2(sin(_time * pace + i) * 6.0, cos(_time * 0.8 + i * 2.0) * 3.0)
		at = Vector2(fposmod(at.x, size.x), fposmod(at.y, size.y)).floor()
		var shine := 0.25 + 0.55 * maxf(0.0, sin(_time * (0.9 + pace) + i * 1.7))
		_motes.draw_rect(Rect2(at, Vector2(1, 1)), Color(motes[0], shine))
		_motes.draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color(motes[0], shine * 0.16))
