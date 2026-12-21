extends Node2D
## One walled room drawn from the tile sprites, with doors to its neighbours.

const TILE := 16
const COLUMNS := 30
const ROWS := 18
const SIZE := Vector2(COLUMNS * TILE, ROWS * TILE)
const DOORS := {
	Vector2i.UP: [Vector2i(14, 0), Vector2i(15, 0)],
	Vector2i.DOWN: [Vector2i(14, 17), Vector2i(15, 17)],
	Vector2i.LEFT: [Vector2i(0, 8), Vector2i(0, 9)],
	Vector2i.RIGHT: [Vector2i(29, 8), Vector2i(29, 9)],
}

var doors: Array = []
var locked := false
var _cells: Array[Texture2D] = []
var _locks: Array[CollisionShape2D] = []
var _closed: Texture2D
var _open: Texture2D


func setup(door_directions: Array, seed_value: int) -> void:
	doors = door_directions
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var textures := {}
	for i in 6:
		textures["floor%d" % i] = SpriteLibrary.frame("cave-floor-%d" % i)
	for i in 5:
		textures["wall%d" % i] = SpriteLibrary.frame("cave-wall-%d" % i)
	_closed = SpriteLibrary.frame("door-closed")
	_open = SpriteLibrary.frame("door-open")
	for y in ROWS:
		for x in COLUMNS:
			var wall := x == 0 or y == 0 or x == COLUMNS - 1 or y == ROWS - 1
			var key := "floor5"
			if wall:
				key = "wall%d" % (1 + random.randi() % 4 if random.randf() < 0.15 else 0)
			elif random.randf() < 0.06:
				key = "floor%d" % (1 + random.randi() % 3)
			_cells.append(textures[key])
	for x in COLUMNS:
		_solid(Vector2i(x, 0))
		_solid(Vector2i(x, ROWS - 1))
	for y in range(1, ROWS - 1):
		_solid(Vector2i(0, y))
		_solid(Vector2i(COLUMNS - 1, y))


func set_locked(value: bool) -> void:
	locked = value
	for shape in _locks:
		shape.set_deferred("disabled", not locked)
	queue_redraw()


func inner() -> Rect2:
	return Rect2(TILE, TILE, SIZE.x - TILE * 2, SIZE.y - TILE * 2)


## The point just inside the room in front of a door.
static func entrance(direction: Vector2i) -> Vector2:
	return SIZE / 2 + Vector2(direction) * (SIZE / 2 - Vector2(TILE, TILE) * 2)


func _solid(cell: Vector2i) -> void:
	var door := false
	for direction: Vector2i in doors:
		door = door or cell in DOORS[direction]
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(TILE, TILE)
	body.position = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
	body.add_child(shape)
	add_child(body)
	if door:
		shape.disabled = true
		_locks.append(shape)


func _draw() -> void:
	for i in _cells.size():
		draw_texture(_cells[i], Vector2(i % COLUMNS, i / COLUMNS) * TILE)
	for direction: Vector2i in doors:
		for cell: Vector2i in DOORS[direction]:
			draw_texture(_closed if locked else _open, Vector2(cell) * TILE)
