extends Node2D
## One walled room in the look of its biome, with doors to its neighbours.

const TILE := 16
## The shores that hold water; the others are lava, bog and neon.
const WATER_SHORES: Array[String] = ["cave-shore", "desert-shore", "garden-shore", "sunken-shore", "mines-shore", "ice-shore"]
## How far from the water an enemy still gets wet.
const WADE := 10.0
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
const POOLS: Array[Vector2i] = [Vector2i(2, 13), Vector2i(8, 2), Vector2i(18, 2), Vector2i(8, 13), Vector2i(18, 13)]

## Places in the wall that hold a torch or a banner, for the left half; the right one mirrors it.
const TORCHES: Array[Vector2i] = [Vector2i(6, 0), Vector2i(0, 5), Vector2i(0, 12)]
const BANNERS: Array[Vector2i] = [Vector2i(4, 0), Vector2i(8, 0)]
const Decor := preload("res://game/decor.gd")

## Tiles the plan has taken for cover: no pond spreads there. Told before the setup.
var kept: Array[Vector2i] = []
## How far a tall wall reaches above the room.
var rise := 0.0
var doors: Array = []
var locked := false
## Things standing in the room: [sprite id, position]. The run adds them to its sorted layer.
var decor: Array = []
## Where torches burn in the walls.
var torches: Array[Vector2] = []
## Floor and walls are turned down by this, so that what stands on them reads.
var _shade := Color.WHITE
## Areas covered by ponds; nothing spawns there.
var ponds: Array[Rect2] = []
## Tiles of real water, not lava or bog: standing by one gets an enemy wet.
var water: Array[Rect2] = []
var _cells: Array[Texture2D] = []
## Inner walls and cover by cell: the body of a wall, null for cover pieces.
var _blocks: Dictionary = {}
var _inner_walls: Array[Vector2i] = []
## Holes by cell: they stop walking but not shots, and a shoved foe falls in.
var pits: Dictionary = {}
## Biomes where a hole glows with lava.
const MOLTEN: Array[String] = ["lava", "hoard"]
var molten := false
var _wall_face: Texture2D
var _wall_top: Texture2D
var _paths := AStarGrid2D.new()
## Flat pictures on the floor and walls: [texture, position].
var _marks: Array = []
var _locks: Array[CollisionShape2D] = []
var _closed: Texture2D
var _open: Texture2D
## Doors that look different from the biome's own: direction -> [closed, open].
var _special: Dictionary = {}


func setup(door_directions: Array, seed_value: int, biome: Dictionary, boss_room := false, door_kinds := {}, plan_walls: Array[Vector2i] = [], plan_pits: Array[Vector2i] = []) -> void:
	_inner_walls = plan_walls
	var dim := float(biome.get("dim", 1.0))
	_shade = Color(dim * 0.97, dim, minf(dim * 1.12, 1.0))
	molten = biome["id"] in MOLTEN
	_wall_face = SpriteLibrary.frame(_list(biome, "walls")[0])
	_wall_top = SpriteLibrary.frame("wall-top") if biome["id"] == "dungeon" else SpriteLibrary.frame(biome["id"] + "-top", 10)
	_paths.region = Rect2i(0, 0, COLUMNS, ROWS)
	_paths.cell_size = Vector2(TILE, TILE)
	_paths.offset = Vector2(TILE, TILE) / 2
	_paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_paths.update()
	for x in COLUMNS:
		for y in ROWS:
			if x == 0 or y == 0 or x == COLUMNS - 1 or y == ROWS - 1:
				_paths.set_point_solid(Vector2i(x, y))
	for cell: Vector2i in plan_walls:
		block(cell)
	for cell: Vector2i in plan_pits:
		pits[cell] = true
		var body: StaticBody2D = _body((Vector2(cell) + Vector2(0.5, 0.5)) * TILE, Vector2(TILE, TILE)).get_parent()
		body.collision_layer = WATER
		_paths.set_point_solid(cell)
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
	# Floors wear in patches, where feet went, and not tile by tile.
	var wear := FastNoiseLite.new()
	wear.seed = seed_value
	wear.frequency = 0.14
	_closed = SpriteLibrary.frame(biome["closed"])
	_open = SpriteLibrary.frame(biome["open"])
	for y in ROWS:
		for x in COLUMNS:
			var texture := floor_base
			if x == 0 or y == 0 or x == COLUMNS - 1 or y == ROWS - 1:
				var id: String = walls[0]
				var worn := random.randf() < 0.1
				var pick := random.randi() % mini(walls.size(), 3)
				var mirrored := Vector2i(mini(x, COLUMNS - 1 - x), y)
				# Torches and hangings keep a beat, the same on both halves; only the wear of the stone is chance.
				if mirrored in TORCHES and biome["torch"] != "":
					id = biome["torch"]
					torches.append((Vector2(x, y) + Vector2(0.5, 0.5)) * TILE)
				elif mirrored in BANNERS and walls.size() > 3:
					id = walls[3]
				elif worn:
					id = walls[pick]
				texture = SpriteLibrary.frame(id)
			elif wear.get_noise_2d(x, y) > 0.22 and random.randf() < 0.55:
				texture = SpriteLibrary.frame(variants[random.randi() % variants.size()])
			elif biome["accent"] != "" and random.randf() < 0.015:
				texture = SpriteLibrary.frame(biome["accent"])
			_cells.append(texture)
	if boss_room:
		_marks.append([SpriteLibrary.frame(biome["rune"]), SIZE / 2 - Vector2(8, 8)])
	_scatter(random, _list(biome, "decals"), random.randi_range(3, 7))
	var hang := _list(biome, "hang")
	if not hang.is_empty():
		for column: int in [3, 9]:
			var picture := SpriteLibrary.frame(hang[random.randi() % hang.size()])
			for x: int in [column, COLUMNS - 1 - column]:
				_marks.append([picture, Vector2(x, 0) * TILE])
	decor = Decor.furnish(random, biome, doors)
	if biome["liquid"] != "":
		# Ponds only where no wall of the plan stands.
		var corners := POOLS.filter(func(at: Vector2i) -> bool:
			# A boss room keeps its corners dry: they are the shelter from rings.
			if boss_room and at.x == 2:
				return false
			return not (plan_walls + plan_pits + kept).any(func(cell: Vector2i) -> bool: return Rect2i(at, Vector2i(4, 3)).grow(1).has_point(cell)))
		var liquid: String = ["water", "lava", "bog", "neon"][random.randi() % 4]
		var last := Vector2i.ZERO
		for i in mini(random.randi_range(0, 2), corners.size()):
			# The second pond lies across from the first, if it can.
			var across := Vector2i(COLUMNS - 4 - last.x, last.y)
			var at: Vector2i = across if i > 0 and across in corners else corners[random.randi() % corners.size()]
			corners.erase(at)
			last = at
			if biome["liquid"] == "shared":
				_shared_pool(liquid, at)
			else:
				_pool(random, at, biome["id"] + "-shore")
			ponds.append(Rect2(Vector2(at) * TILE, Vector2(4, 3) * TILE))
			var pond := Rect2(Vector2(at) * TILE, Vector2(4, 3) * TILE).grow(10)
			decor = decor.filter(func(item: Array) -> bool: return not pond.has_point(item[1]))
	for cell: Vector2i in plan_walls + plan_pits:
		var tile := Rect2(Vector2(cell) * TILE, Vector2(TILE, TILE))
		decor = decor.filter(func(item: Array) -> bool: return not tile.grow(4).has_point(item[1]))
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


## True at the edge of water or on a bridge over it.
func wets(point: Vector2) -> bool:
	return water.any(func(tile: Rect2) -> bool: return tile.grow(WADE).has_point(point))


## Makes a tile solid: an inner wall, or a piece of cover standing on it.
func block(cell: Vector2i) -> void:
	_blocks[cell] = _body((Vector2(cell) + Vector2(0.5, 0.5)) * TILE, Vector2(TILE, TILE)).get_parent()
	_paths.set_point_solid(cell)


## The floor gives way: from now on these cells are holes. The art of the hall shows them already.
func open_pits(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if pits.has(cell):
			continue
		pits[cell] = true
		var body: StaticBody2D = _body((Vector2(cell) + Vector2(0.5, 0.5)) * TILE, Vector2(TILE, TILE)).get_parent()
		body.collision_layer = WATER
		_paths.set_point_solid(cell)


func unblock(cell: Vector2i) -> void:
	if _blocks.has(cell):
		_blocks[cell].queue_free()
		_blocks.erase(cell)
		_paths.set_point_solid(cell, false)


## True inside an inner wall or a piece of cover.
func blocked(point: Vector2) -> bool:
	return _blocks.has(Vector2i((point / TILE).floor()))


## True over a hole.
func pit(point: Vector2) -> bool:
	return pits.has(Vector2i((point / TILE).floor()))


## True when nothing solid stands between two points.
func sees(from: Vector2, to: Vector2) -> bool:
	var steps := int(from.distance_to(to) / 6) + 1
	for i in steps + 1:
		if blocked(from.lerp(to, float(i) / steps)):
			return false
	return true


## True when a body, not only a line, can go straight there.
func walks(from: Vector2, to: Vector2) -> bool:
	var side := from.direction_to(to).orthogonal() * 7
	if not (sees(from + side, to + side) and sees(from - side, to - side)):
		return false
	var steps := int(from.distance_to(to) / 6) + 1
	for i in steps + 1:
		var point := from.lerp(to, float(i) / steps)
		if pit(point + side) or pit(point - side):
			return false
	return true


## The way to walk from one point to another around the walls.
func way(from: Vector2, to: Vector2) -> Vector2:
	var start := Vector2i((from / TILE).floor()).clamp(Vector2i.ZERO, Vector2i(COLUMNS - 1, ROWS - 1))
	var goal := Vector2i((to / TILE).floor()).clamp(Vector2i.ZERO, Vector2i(COLUMNS - 1, ROWS - 1))
	var path := _paths.get_point_path(start, goal, true)
	return from.direction_to(path[1]) if path.size() > 1 else from.direction_to(to)


## The nearest point that is not inside something solid.
func free_near(point: Vector2) -> Vector2:
	if not blocked(point) and not pit(point):
		return point
	for ring in range(1, 8):
		for i in 8:
			var next := point + Vector2.from_angle(TAU * i / 8) * ring * TILE
			if inner().has_point(next) and not blocked(next) and not pit(next):
				return next
	return point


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
		# Stains and rubble gather towards the walls; the middle is trodden clean.
		var cell := Vector2(random.randi_range(2, COLUMNS - 3), random.randi_range(2, ROWS - 3))
		if random.randf() < 0.75:
			cell.y = 2.0 + random.randi() % 2 if random.randf() < 0.5 else ROWS - 3.0 - random.randi() % 2
		_marks.append([SpriteLibrary.frame(ids[random.randi() % ids.size()]), cell * TILE])


## The dungeon has no shore of its own: plain squares of the shared liquids.
func _shared_pool(liquid: String, at: Vector2i) -> void:
	for y in 3:
		for x in 4:
			var cell := at + Vector2i(x, y)
			if liquid == "water":
				water.append(Rect2(Vector2(cell) * TILE, Vector2(TILE, TILE)))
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
		if shore in WATER_SHORES:
			water.append(Rect2(Vector2(cell) * TILE, Vector2(TILE, TILE)))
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
		draw_texture(_cells[i], Vector2(i % COLUMNS, i / COLUMNS) * TILE, _shade)
	for mark: Array in _marks:
		draw_texture(mark[0], mark[1], _shade)
	_draw_pits()
	# Inner walls: a shadow on the floor, the face below, the cap above it.
	for cell: Vector2i in _inner_walls:
		if not Vector2i(cell.x, cell.y + 1) in _inner_walls:
			draw_rect(Rect2(Vector2(cell.x, cell.y + 1) * TILE, Vector2(TILE, 5)), Color(0, 0, 0, 0.35))
	for cell: Vector2i in _inner_walls:
		var below := Vector2i(cell.x, cell.y + 1) in _inner_walls
		draw_texture(_wall_top if below else _wall_face, Vector2(cell) * TILE, _shade.lightened(0.45))
		var box := Rect2(Vector2(cell) * TILE, Vector2(TILE, TILE))
		for side: Array in [[Vector2i.LEFT, box.position, Vector2(1, TILE)], [Vector2i.RIGHT, box.position + Vector2(TILE - 1, 0), Vector2(1, TILE)],
				[Vector2i.UP, box.position, Vector2(TILE, 1)], [Vector2i.DOWN, box.position + Vector2(0, TILE - 1), Vector2(TILE, 1)]]:
			if not cell + side[0] in _inner_walls:
				draw_rect(Rect2(side[1], side[2]), Color("0b0816"))
	for direction: Vector2i in doors:
		var pair: Array = _special.get(direction, [_closed, _open])
		for cell: Vector2i in DOORS[direction]:
			draw_texture(pair[0] if locked else pair[1], Vector2(cell) * TILE)


## Holes are pieced from the pack's pit tiles, molten ones from the lava shore.
func _draw_pits() -> void:
	for cell: Vector2i in pits:
		var where := Vector2(cell) * TILE
		if molten:
			var mask := 0
			for side in 4:
				if pits.has(cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][side]):
					mask |= 1 << side
			draw_texture(SpriteLibrary.frame("lava-shore", mask), where)
		else:
			draw_texture(SpriteLibrary.frame(pit_tile(cell)), where, _shade)


## The piece for a hole's cell: a corner, an edge or the dark middle.
func pit_tile(cell: Vector2i) -> String:
	var up := not pits.has(cell + Vector2i.UP)
	var down := not pits.has(cell + Vector2i.DOWN)
	var left := not pits.has(cell + Vector2i.LEFT)
	var right := not pits.has(cell + Vector2i.RIGHT)
	if (up or down) and (left or right):
		return "tile-pit-c-%s%s" % ["n" if up else "s", "w" if left else "e"]
	if up or down or left or right:
		return "tile-pit-" + ("n" if up else "s" if down else "w" if left else "e")
	return "tile-pit"
