extends RefCounted
## Tactical plans of a room. A plan fixes the idea (lanes to hold, pillars to circle,
## bunkers to hide in); the seed moves and drops its pieces. Cells are room tiles.

const FIGHT: Array[String] = ["scatter", "pillars", "bunkers", "lanes", "ring", "crossfire", "chambers", "zigzag", "arena", "depot"]
## Boss rooms stay roomy: bosses are wide and charge.
const BOSS: Array[String] = ["open", "corners", "posts"]
const OTHER: Array[String] = ["open"]
## Where the holes of a plan go.
const PITS := {"ring": [Rect2i(13, 8, 4, 2)], "arena": [Rect2i(13, 8, 4, 2)],
	"pillars": [Rect2i(9, 8, 2, 2), Rect2i(19, 8, 2, 2)], "lanes": [Rect2i(10, 8, 2, 2), Rect2i(18, 8, 2, 2)]}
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
			for x: int in [7, 11, 17, 21]:
				for y: int in [4, 12]:
					_fill(walls, x, y, 2, 2)
			_drop_barrels(barrels, dice, 2)
		"bunkers":
			for corner: Vector2i in [Vector2i(6, 4), Vector2i(21, 4), Vector2i(6, 12), Vector2i(21, 12)]:
				var east := corner.x > 15
				var south := corner.y > 8
				_fill(walls, corner.x, corner.y + (1 if south else 0), 3, 1)
				_fill(walls, corner.x + (2 if east else 0), corner.y, 1, 2)
			_drop_barrels(barrels, dice, 2)
		"lanes":
			# Two long corridors with three ways through each.
			for y: int in [5, 12]:
				for segment: Vector2i in [Vector2i(5, 4), Vector2i(11, 3), Vector2i(16, 3), Vector2i(21, 4)]:
					_fill(walls, segment.x, y, segment.y, 1)
			_drop_barrels(barrels, dice, 3)
		"ring":
			# A circle of cover round the middle, with a way in from every side.
			for y: int in [5, 12]:
				_fill(walls, 9, y, 4, 1)
				_fill(walls, 17, y, 4, 1)
			for x: int in [9, 20]:
				_fill(walls, x, 6, 1, 2)
				_fill(walls, x, 10, 1, 2)
			_drop_barrels(barrels, dice, 3)
		"crossfire":
			# A cross open in the middle.
			for y: int in [8, 9]:
				_fill(walls, 8, y, 4, 1)
				_fill(walls, 18, y, 4, 1)
			for x: int in [14, 15]:
				_fill(walls, x, 5, 1, 2)
				_fill(walls, x, 11, 1, 2)
			_drop_barrels(barrels, dice, 2)
		"chambers":
			# Three rooms; every partition has two doorways.
			for x: int in [9, 20]:
				for y: int in [1, 7, 13]:
					_fill(walls, x, y, 1, 4)
			_drop_barrels(barrels, dice, 3)
		"zigzag":
			var from_top := dice.randf() < 0.5
			var places := [6, 11, 18, 23]
			for i in 4:
				var top := (i % 2 == 0) == from_top
				_fill(walls, places[i], 1 if top else 12, 1, 5)
			_drop_barrels(barrels, dice, 3)
		"arena":
			for x: int in [4, 23]:
				for y: int in [3, 13]:
					_fill(walls, x, y, 3, 2)
			_drop_barrels(barrels, dice, 2)
		"depot":
			for x in [6, 11, 18, 23]:
				for y in [4, 11]:
					if dice.randf() < 0.75:
						_fill(crates, x, y, 2, 3 if y == 4 else 2)
			_drop_barrels(barrels, dice, 4)
		"corners":
			# Four bent heaps between the corners and the middle; the corners stay free.
			for x: int in [7, 20]:
				for y: int in [5, 11]:
					_fill(walls, x, y + (0 if y < 8 else 1), 3, 1)
					_fill(walls, x + (0 if x < 15 else 2), y + (1 if y < 8 else 0), 1, 1)
		"posts":
			for x: int in [9, 19]:
				for y: int in [4, 12]:
					_fill(walls, x, y, 2, 2)
			_drop_barrels(barrels, dice, 2)
	_shelve(plan, barrels, [walls, crates], dice)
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


## Nothing to hide behind lasts for ever: walls are built of crates.
static func _soften(plan: Dictionary) -> void:
	plan["crates"].append_array(plan["walls"])
	plan["walls"].clear()


## Holes to knock foes into, in some rooms of a few plans. They lie the same on both
## sides of the room, clear of its cover.
static func _dig(plan: String, dice: RandomNumberGenerator, taken: Dictionary) -> Array[Vector2i]:
	var pits: Array[Vector2i] = []
	if not PITS.has(plan) or dice.randf() >= PIT_CHANCE:
		return pits
	for patch: Rect2i in PITS[plan]:
		for x in range(patch.position.x, patch.end.x):
			for y in range(patch.position.y, patch.end.y):
				if not taken.has(Vector2i(x, y)):
					pits.append(Vector2i(x, y))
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


## A barrel stands against some cover, where one would put it down, and never over a hole.
static func _shelve(plan: String, barrels: Dictionary, solid: Array, dice: RandomNumberGenerator) -> void:
	var places: Array[Vector2i] = []
	for kind: Dictionary in solid:
		for cell: Vector2i in kind:
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var next := cell + step
				if Rect2i(3, 3, COLUMNS - 6, ROWS - 6).has_point(next) and not next in places \
						and not solid.any(func(other: Dictionary) -> bool: return other.has(next)) \
						and not PITS.get(plan, []).any(func(patch: Rect2i) -> bool: return patch.has_point(next)):
					places.append(next)
	var count := barrels.size()
	if places.is_empty():
		return
	barrels.clear()
	for i in mini(count, places.size()):
		barrels[places.pop_at(dice.randi() % places.size())] = true


static func _drop_barrels(into: Dictionary, dice: RandomNumberGenerator, most: int) -> void:
	for i in dice.randi_range(1, most):
		into[Vector2i(dice.randi_range(5, 24), dice.randi_range(3, 14))] = true
