extends RefCounted
## Tactical plans of a room. A plan fixes the idea (lanes to hold, pillars to circle,
## bunkers to hide in); the seed moves and drops its pieces. Cells are room tiles.

const FIGHT: Array[String] = ["scatter", "pillars", "bunkers", "lanes", "ring", "crossfire", "chambers", "zigzag", "arena", "depot"]
## Boss rooms stay roomy: bosses are wide and charge.
const BOSS: Array[String] = ["open", "corners", "posts"]
const OTHER: Array[String] = ["open", "corners", "arena"]
const PIT_CHANCE := 0.5
const COLUMNS := 30
const ROWS := 18
## The floor in front of each of the four doors stays free.
const CLEAR: Array[Rect2i] = [Rect2i(13, 1, 4, 4), Rect2i(13, 13, 4, 4), Rect2i(1, 7, 4, 4), Rect2i(25, 7, 4, 4)]


## {"walls": cells, "crates": cells, "barrels": cells, "pits": cells} for the named plan.
static func build(plan: String, seed_value: int) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var walls := {}
	var crates := {}
	var barrels := {}
	match plan:
		"scatter":
			for i in dice.randi_range(5, 7):
				var at := Vector2i(dice.randi_range(5, 23), dice.randi_range(3, 13))
				_fill(crates, at.x, at.y, dice.randi_range(1, 2), dice.randi_range(1, 2))
			_drop_barrels(barrels, dice, 3)
		"pillars":
			var rows := [4, 12]
			for x in [6, 11, 17, 22]:
				for y: int in rows:
					if dice.randf() < 0.85:
						_fill(walls, x, y + dice.randi_range(-1, 0), 2, 2)
			_drop_barrels(barrels, dice, 2)
		"bunkers":
			for corner: Vector2i in [Vector2i(6, 4), Vector2i(21, 4), Vector2i(6, 12), Vector2i(21, 12)]:
				var east := corner.x > 15
				var south := corner.y > 8
				_fill(walls, corner.x, corner.y + (1 if south else 0), 3, 1)
				_fill(walls, corner.x + (0 if east else 2), corner.y, 1, 2)
				if dice.randf() < 0.7:
					_fill(crates, corner.x + (1 if east else 1), corner.y + (0 if south else 1), 1, 1)
			_drop_barrels(barrels, dice, 2)
		"lanes":
			for y in [5, 12]:
				var gap := dice.randi_range(9, 17)
				_fill(walls, 6, y, 18, 1)
				for x in range(gap, gap + 3):
					walls.erase(Vector2i(x, y))
					if dice.randf() < 0.5:
						crates[Vector2i(x, y)] = true
			_drop_barrels(barrels, dice, 3)
		"ring":
			_fill(walls, 12 + dice.randi_range(0, 1), 7, 5, 3)
			for x: int in [8, 21]:
				_fill(crates, x, 4, 2, 1)
				_fill(crates, x, 13, 2, 1)
			_drop_barrels(barrels, dice, 3)
		"crossfire":
			var x := 14 + dice.randi_range(0, 1)
			_fill(walls, x, 5, 1, 8)
			_fill(walls, 9, 8, 12, 1)
			for i in dice.randi_range(2, 4):
				_fill(crates, dice.randi_range(5, 23), [4, 13][i % 2], 2, 1)
			_drop_barrels(barrels, dice, 2)
		"chambers":
			for x in [9, 20]:
				_fill(walls, x, 3, 1, 12)
				var door := dice.randi_range(4, 10)
				for y in range(door, door + 3):
					walls.erase(Vector2i(x, y))
				for y in range(8, 10):
					walls.erase(Vector2i(x, y))
					if dice.randf() < 0.6:
						crates[Vector2i(x, y)] = true
			_drop_barrels(barrels, dice, 3)
		"zigzag":
			var from_top := dice.randf() < 0.5
			for i in 4:
				var x := 7 + i * 5 + (1 if i > 1 else 0)
				var top := (i % 2 == 0) == from_top
				_fill(walls, x, 1 if top else 9, 1, 8)
			_drop_barrels(barrels, dice, 3)
		"arena":
			var deep := dice.randi_range(2, 3)
			var wide := dice.randi_range(4, 6)
			for x: int in [1, 29 - wide]:
				for y: int in [1, 17 - deep]:
					_fill(walls, x, y, wide, deep)
			for i in 2:
				_fill(crates, dice.randi_range(8, 20), dice.randi_range(5, 11), 2, 2)
			_drop_barrels(barrels, dice, 2)
		"depot":
			for x in [6, 11, 18, 23]:
				for y in [4, 11]:
					if dice.randf() < 0.75:
						_fill(crates, x, y, 2, 3 if y == 4 else 2)
			_drop_barrels(barrels, dice, 4)
		"corners":
			for x: int in [1, 26]:
				for y: int in [1, 14]:
					_fill(walls, x, y, 3, 3)
		"posts":
			for x: int in [7, 21]:
				for y: int in [5, 11]:
					_fill(walls, x, y, 2, 2)
			_drop_barrels(barrels, dice, 2)
	# Mirroring doubles the plans; the doors are symmetrical enough for it.
	var flip_x := dice.randf() < 0.5
	var flip_y := dice.randf() < 0.5
	var result := {}
	var taken := {}
	for pair: Array in [["walls", walls], ["crates", crates], ["barrels", barrels]]:
		var cells: Array[Vector2i] = []
		for cell: Vector2i in pair[1]:
			var turned := Vector2i(COLUMNS - 1 - cell.x if flip_x else cell.x, ROWS - 1 - cell.y if flip_y else cell.y)
			if turned.x < 1 or turned.y < 1 or turned.x > COLUMNS - 2 or turned.y > ROWS - 2 or taken.has(turned):
				continue
			if CLEAR.any(func(rect: Rect2i) -> bool: return rect.has_point(turned)):
				continue
			taken[turned] = true
			cells.append(turned)
		result[pair[0]] = cells
	_open_up(result, taken)
	_soften(result)
	# Thinning a solid block can leave a free tile with no way to it.
	taken.clear()
	for kind: String in ["crates", "barrels"]:
		for cell: Vector2i in result[kind]:
			taken[cell] = true
	_open_up(result, taken)
	result["pits"] = _dig(plan, dice, taken)
	return result


## Nothing to hide behind lasts for ever: walls become crates, thinned out so that a
## long one is not a chore to get through. The blocks in the corners are left out.
static func _soften(plan: Dictionary) -> void:
	for cell: Vector2i in plan["walls"]:
		var corner := (cell.x < 7 or cell.x > 22) and (cell.y < 4 or cell.y > 13)
		if not corner and posmod(cell.x + cell.y, 3) != 0:
			plan["crates"].append(cell)
	plan["walls"].clear()


## Holes to knock foes into, in some fight rooms. A patch keeps a free tile all
## round it, so it can never close a way through.
static func _dig(plan: String, dice: RandomNumberGenerator, taken: Dictionary) -> Array[Vector2i]:
	var pits: Array[Vector2i] = []
	if not plan in FIGHT or dice.randf() >= PIT_CHANCE:
		return pits
	var used := taken.duplicate()
	var patches := dice.randi_range(1, 2)
	for attempt in 40:
		if patches == 0:
			break
		var patch := Rect2i(dice.randi_range(3, 24), dice.randi_range(3, 12), dice.randi_range(2, 3), 2)
		var around := patch.grow(1)
		if CLEAR.any(func(rect: Rect2i) -> bool: return rect.intersects(around)) \
				or used.keys().any(func(cell: Vector2i) -> bool: return around.has_point(cell)):
			continue
		for x in range(patch.position.x, patch.end.x):
			for y in range(patch.position.y, patch.end.y):
				pits.append(Vector2i(x, y))
				used[Vector2i(x, y)] = true
		patches -= 1
	return pits


## Drops pieces until every free tile can be walked to from the top door.
static func _open_up(plan: Dictionary, taken: Dictionary) -> void:
	for attempt in 200:
		var reached := {Vector2i(14, 2): true}
		var queue: Array[Vector2i] = [Vector2i(14, 2)]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var next := cell + step
				if next.x >= 1 and next.y >= 1 and next.x <= COLUMNS - 2 and next.y <= ROWS - 2 and not taken.has(next) and not reached.has(next):
					reached[next] = true
					queue.append(next)
		if reached.size() == (COLUMNS - 2) * (ROWS - 2) - taken.size():
			return
		for kind: String in ["barrels", "crates", "walls"]:
			if not plan[kind].is_empty():
				taken.erase(plan[kind].pop_back())
				break


static func _fill(into: Dictionary, x: int, y: int, wide: int, tall: int) -> void:
	for j in tall:
		for i in wide:
			into[Vector2i(x + i, y + j)] = true


static func _drop_barrels(into: Dictionary, dice: RandomNumberGenerator, most: int) -> void:
	for i in dice.randi_range(1, most):
		into[Vector2i(dice.randi_range(5, 24), dice.randi_range(3, 14))] = true
