extends Node2D
## One walled room in the look of its biome, with doors to its neighbours.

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
## Physics layer of the ponds: they stop the hero, enemies wade through.
const WATER := 8
## Top left tile of each place a pool may take, clear of the doors and the HUD.
const POOLS: Array[Vector2i] = [Vector2i(1, 14), Vector2i(8, 1), Vector2i(19, 1), Vector2i(8, 14), Vector2i(18, 14)]

var doors: Array = []
var locked := false
## Things standing in the room: [sprite id, position]. The run adds them to its sorted layer.
var decor: Array = []
## Areas covered by ponds; nothing spawns there.
var ponds: Array[Rect2] = []
var _cells: Array[Texture2D] = []
## Flat pictures on the floor and walls: [texture, position].
var _marks: Array = []
var _locks: Array[CollisionShape2D] = []
var _closed: Texture2D
var _open: Texture2D
## Doors that look different from the biome's own: direction -> [closed, open].
var _special: Dictionary = {}


func setup(door_directions: Array, seed_value: int, biome: Dictionary, boss_room := false, door_kinds := {}) -> void:
	# Below traps, sanctuaries and the big door, which lie flat on the floor.
	z_index = -2
	doors = door_directions
	for direction: Vector2i in door_kinds:
		var prefix: String = "pr-door-" + door_kinds[direction]
		_special[direction] = [SpriteLibrary.frame(prefix + "-closed"), SpriteLibrary.frame(prefix + "-open")]
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var floor_base := SpriteLibrary.frame(biome["floor"])
	var variants := _list(biome, "variants")
	var walls := _list(biome, "walls")
	_closed = SpriteLibrary.frame(biome["closed"])
	_open = SpriteLibrary.frame(biome["open"])
	for y in ROWS:
		for x in COLUMNS:
			var texture := floor_base
			if x == 0 or y == 0 or x == COLUMNS - 1 or y == ROWS - 1:
				var id: String = walls[0]
				if random.randf() < 0.15:
					id = biome["torch"] if random.randf() < 0.3 else walls[random.randi() % walls.size()]
				texture = SpriteLibrary.frame(id)
			elif random.randf() < 0.06:
				texture = SpriteLibrary.frame(variants[random.randi() % variants.size()])
			elif biome["accent"] != "" and random.randf() < 0.015:
				texture = SpriteLibrary.frame(biome["accent"])
			_cells.append(texture)
	if boss_room:
		_marks.append([SpriteLibrary.frame(biome["rune"]), SIZE / 2 - Vector2(8, 8)])
	_scatter(random, _list(biome, "decals"), random.randi_range(3, 7))
	for i in random.randi_range(0, 3):
		var hang := _list(biome, "hang")
		if not hang.is_empty():
			_marks.append([SpriteLibrary.frame(hang[random.randi() % hang.size()]), Vector2(random.randi_range(2, 11) * TILE, 0)])
	_add_props(random, _list(biome, "props"), _list(biome, "unique"))
	if biome["liquid"] != "":
		var corners := POOLS.duplicate()
		for i in random.randi_range(0, 2):
			var at: Vector2i = corners.pop_at(random.randi() % corners.size())
			if biome["liquid"] == "shared":
				_shared_pool(random, at)
			else:
				_pool(random, at, biome["id"] + "-shore")
			ponds.append(Rect2(Vector2(at) * TILE, Vector2(4, 3) * TILE))
			var pond := Rect2(Vector2(at) * TILE, Vector2(4, 3) * TILE).grow(10)
			decor = decor.filter(func(item: Array) -> bool: return not pond.has_point(item[1]))
	for x in COLUMNS:
		_solid(Vector2i(x, 0))
		_solid(Vector2i(x, ROWS - 1))
	# The caps of the lower wall.
	for x in range(1, COLUMNS - 1):
		if not Vector2i(x, ROWS - 1) in DOORS[Vector2i.DOWN]:
			var cap := SpriteLibrary.frame("wall-top") if biome["id"] == "dungeon" else SpriteLibrary.frame(biome["id"] + "-top", 10)
			_marks.append([cap, Vector2(x, ROWS - 1) * TILE])
	if biome["id"] == "dungeon" and random.randf() < 0.4:
		_closed = SpriteLibrary.frame("shared-door")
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


static func _list(row: Dictionary, column: String) -> PackedStringArray:
	return String(row[column]).split("|", false)


func _scatter(random: RandomNumberGenerator, ids: PackedStringArray, count: int) -> void:
	for i in count:
		if ids.is_empty():
			return
		var cell := Vector2(random.randi_range(2, COLUMNS - 3), random.randi_range(2, ROWS - 3))
		_marks.append([SpriteLibrary.frame(ids[random.randi() % ids.size()]), cell * TILE])


## Props line the walls, clear of the doorways, so they never block the way.
func _add_props(random: RandomNumberGenerator, props: PackedStringArray, unique: PackedStringArray) -> void:
	for i in random.randi_range(5, 9):
		if not props.is_empty():
			decor.append([props[random.randi() % props.size()], _edge_point(random)])
	if not unique.is_empty() and random.randf() < 0.5:
		decor.append([unique[random.randi() % unique.size()], _edge_point(random)])


func _edge_point(random: RandomNumberGenerator) -> Vector2:
	var side := random.randi() % 4
	var along := random.randf_range(0.14, 0.4) + (0.46 if random.randf() < 0.5 else 0.0)
	if side < 2:
		return Vector2(along * SIZE.x, 30.0 if side == 0 else SIZE.y - 20)
	return Vector2(26.0 if side == 2 else SIZE.x - 26, along * SIZE.y)


## The dungeon has no shore of its own: plain squares of the shared liquids.
func _shared_pool(random: RandomNumberGenerator, at: Vector2i) -> void:
	var liquid: String = ["water", "lava", "bog", "neon"][random.randi() % 4]
	for y in 3:
		for x in 4:
			var cell := at + Vector2i(x, y)
			if x == 2:
				_marks.append([SpriteLibrary.frame("shared-bridge"), Vector2(cell) * TILE])
				continue
			_marks.append([SpriteLibrary.frame("shared-liquid-" + liquid), Vector2(cell) * TILE])
			var body: StaticBody2D = _body((Vector2(cell) + Vector2(0.5, 0.5)) * TILE, Vector2(TILE, TILE)).get_parent()
			body.collision_layer = WATER


## A 4 x 3 pond with a few corners bitten off. The shore frame is the mask of
## wet neighbours: 1 up, 2 right, 4 down, 8 left.
func _pool(random: RandomNumberGenerator, at: Vector2i, shore: String) -> void:
	var wet := {}
	for y in 3:
		for x in 4:
			wet[at + Vector2i(x, y)] = true
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 2), Vector2i(3, 2)]:
		if random.randf() < 0.5:
			wet.erase(at + corner)
	for cell: Vector2i in wet:
		var mask := 0
		for i in 4:
			if wet.has(cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][i]):
				mask |= 1 << i
		_marks.append([SpriteLibrary.frame(shore, mask), Vector2(cell) * TILE])
		# A bridge crosses the pond; it can be walked on.
		if cell.x == at.x + 2:
			_marks.append([SpriteLibrary.frame(shore.replace("-shore", "-bridge")), Vector2(cell) * TILE])
			continue
		var body: StaticBody2D = _body((Vector2(cell) + Vector2(0.5, 0.5)) * TILE, Vector2(TILE, TILE)).get_parent()
		body.collision_layer = WATER


func _solid(cell: Vector2i) -> void:
	var door := false
	for direction: Vector2i in doors:
		door = door or cell in DOORS[direction]
	var shape := _body((Vector2(cell) + Vector2(0.5, 0.5)) * TILE, Vector2(TILE, TILE))
	if door:
		shape.disabled = true
		_locks.append(shape)


func _body(centre: Vector2, size: Vector2) -> CollisionShape2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = size
	body.position = centre
	body.add_child(shape)
	add_child(body)
	return shape


func _draw() -> void:
	for i in _cells.size():
		draw_texture(_cells[i], Vector2(i % COLUMNS, i / COLUMNS) * TILE)
	for mark: Array in _marks:
		draw_texture(mark[0], mark[1])
	for direction: Vector2i in doors:
		var pair: Array = _special.get(direction, [_closed, _open])
		for cell: Vector2i in DOORS[direction]:
			draw_texture(pair[0] if locked else pair[1], Vector2(cell) * TILE)
