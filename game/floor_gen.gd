extends RefCounted
## A stage is a handful of rooms on a grid: start, fights, two special rooms and a boss.
## The first stage of a floor has one room more, the sacrificial altar.

const Layouts := preload("res://game/layouts.gd")
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const SERVICES := ["smith", "alchemist", "oracle", "captive", "mystic", "secret"]
const FIGHTS := 4


static func generate(random: RandomNumberGenerator, stage: int) -> Dictionary:
	var order: Array[Vector2i] = [Vector2i.ZERO]
	var links := {Vector2i.ZERO: []}
	while order.size() < FIGHTS + 4 + (1 if stage == 1 else 0):
		var from: Vector2i = order[random.randi() % order.size()]
		var to: Vector2i = from + DIRS[random.randi() % DIRS.size()]
		if links.has(to):
			continue
		links[from].append(to - from)
		links[to] = [from - to]
		order.append(to)
	# The boss sits at the dead end farthest from the start.
	var boss: Vector2i = order[-1]
	for cell in order:
		if links[cell].size() == 1 and cell != Vector2i.ZERO and _steps(links, cell) > _steps(links, boss):
			boss = cell
	var rest: Array = order.slice(1).filter(func(cell: Vector2i) -> bool: return cell != boss)
	_shuffle(rest, random)
	var special := ["chest", "merchant" if stage == 2 else SERVICES[random.randi() % SERVICES.size()]]
	if stage == 1:
		special.append("altar")
	# Wherever two rooms touch there is a door.
	for cell in order:
		for direction: Vector2i in DIRS:
			if links.has(cell + direction) and not links[cell].has(direction):
				links[cell].append(direction)
	var cells := {}
	for cell in order:
		cells[cell] = {"type": "fight", "doors": links[cell], "cleared": false, "visited": false, "used": false}
	cells[Vector2i.ZERO]["type"] = "start"
	cells[boss]["type"] = "boss" if stage == 2 else "mini"
	for i in special.size():
		cells[rest[i]]["type"] = special[i]
	_plan(cells, random)
	_promise(cells, stage, random)
	return cells


## Each fight room of a stage promises something else; one holds a locked
## chest, another the key to it, and one wall somewhere is cracked.
static func _promise(cells: Dictionary, stage: int, random: RandomNumberGenerator) -> void:
	var fights: Array = cells.keys().filter(func(cell: Vector2i) -> bool: return cells[cell]["type"] == "fight")
	var prizes := ["weapon", "health", "risk", "boon" if stage == 1 else "coins"]
	_shuffle(prizes, random)
	for i in fights.size():
		cells[fights[i]]["prize"] = prizes[i % prizes.size()]
	_shuffle(fights, random)
	if fights.size() > 1:
		cells[fights[0]]["cache"] = true
		cells[fights[1]]["key"] = true
	if fights.size() > 2:
		cells[fights[2]]["trial"] = ["survive", "clean", "swift"][random.randi() % 3]
	# The biome's own trouble strikes two of the fights, never the one of the trial.
	for i in [0, 3]:
		if fights.size() > i:
			cells[fights[i]]["event"] = true
	var walls: Array = cells.keys().filter(func(cell: Vector2i) -> bool: return cells[cell]["type"] in ["fight", "start"])
	# The upper wall shows its face, so a room without a door there comes first.
	var faced: Array = walls.filter(func(cell: Vector2i) -> bool: return not Vector2i.UP in cells[cell]["doors"])
	if not faced.is_empty():
		walls = faced
	cells[walls[random.randi() % walls.size()]]["crack"] = true


## The single room of a Boss Rush stage.
static func arena(random: RandomNumberGenerator, stage: int) -> Dictionary:
	var cells := {Vector2i.ZERO: {"type": "boss" if stage == 2 else "mini", "doors": [], "cleared": false, "visited": false, "used": false}}
	_plan(cells, random)
	return cells


## Gives each room its tactical plan; fight rooms of a stage do not repeat one.
static func _plan(cells: Dictionary, random: RandomNumberGenerator) -> void:
	var fights: Array = Layouts.FIGHT.duplicate()
	_shuffle(fights, random)
	for cell: Vector2i in cells:
		var type: String = cells[cell]["type"]
		if type == "fight":
			cells[cell]["plan"] = fights.pop_back()
		elif type in ["mini", "boss"]:
			cells[cell]["plan"] = Layouts.BOSS[random.randi() % Layouts.BOSS.size()]
		else:
			cells[cell]["plan"] = "open" if type == "start" else Layouts.OTHER[random.randi() % Layouts.OTHER.size()]


static func _steps(links: Dictionary, target: Vector2i) -> int:
	var distance := {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for direction: Vector2i in links[cell]:
			if not distance.has(cell + direction):
				distance[cell + direction] = distance[cell] + 1
				queue.append(cell + direction)
	return distance.get(target, 0)


static func _shuffle(array: Array, random: RandomNumberGenerator) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := random.randi() % (i + 1)
		var value: Variant = array[i]
		array[i] = array[j]
		array[j] = value
