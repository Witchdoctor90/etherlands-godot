extends Control
## Rooms seen so far and their neighbours. Its place is the right upper corner of a window of a few
## rooms: a wider floor slides under it, so that nothing ever leaves the screen.

const SHEET := preload("res://assets/map/rooms.png")
## The pictures of the sheet in their order; the second row holds the same ones gone dim.
const PICTURES: Array[String] = ["fight", "mini", "boss", "chest", "merchant", "smith", "alchemist", "oracle", "captive", "mystic",
	"secret", "unknown", "altar", "start", "exit", "done", "lock"]
const PICTURE := 13
const TILE := 17
const STEP := 20
## How many rooms the window holds.
const WINDOW := Vector2i(5, 4)
const FRAMES := {"mini": Color("e04ab0"), "boss": Color("ff5566"), "chest": Color("e8962a"), "merchant": Color("c98a4a"), "smith": Color("8f9ac0"),
	"alchemist": Color("4fb872"), "oracle": Color("9a78e8"), "captive": Color("c9a04a"), "mystic": Color("49c4ea"), "secret": Color("b838a8"),
	"altar": Color("e8b04a"), "start": Color("4fb872")}
const PLAIN := Color("6a5aa8")
const PATH := Color("6a5aa8")
const DARK := Color("0b0816")

var cells: Dictionary = {}
var current := Vector2i.ZERO
var keys := 0
var _pulse := 0.0


func show_map(map: Dictionary, at: Vector2i) -> void:
	cells = map
	current = at
	queue_redraw()


func _process(delta: float) -> void:
	var lit := fmod(_pulse, 1.2) < 0.8
	_pulse += delta
	if lit != (fmod(_pulse, 1.2) < 0.8):
		queue_redraw()


## Rooms the hero knows of: those visited, those next to them, and those a scroll has shown.
func known() -> Dictionary:
	var seen := {}
	for cell: Vector2i in cells:
		if cells[cell]["visited"]:
			seen[cell] = true
			for direction: Vector2i in cells[cell]["doors"]:
				seen[cell + direction] = true
		elif cells[cell].get("revealed", false):
			seen[cell] = true
	return seen


## The rooms the window shows: all of them when they fit, else those round the hero.
func window(seen: Dictionary) -> Rect2i:
	var first := current
	var last := current
	for cell: Vector2i in seen:
		first = first.min(cell)
		last = last.max(cell)
	var size_in_rooms := (last - first + Vector2i.ONE).min(WINDOW)
	var start := (current - WINDOW / 2).clamp(first, (last - size_in_rooms + Vector2i.ONE).max(first))
	return Rect2i(start, size_in_rooms)


## What stands for a room, and whether there is nothing left to do in it.
static func picture(room: Dictionary) -> Array:
	var type: String = room["type"]
	if type in ["mini", "boss"]:
		return ["exit" if room["cleared"] else type, false]
	if type == "start":
		return [type, room["visited"]]
	if type in PICTURES and type != "fight":
		return [type, room["used"]]
	if room["visited"] and room["cleared"]:
		return ["done", true]
	return ["fight" if room["visited"] or room.get("revealed", false) else "unknown", false]


func _draw() -> void:
	if cells.is_empty() or not cells.has(current):
		return
	var seen := known()
	var view := window(seen)
	var corner := Vector2(-view.size.x * STEP, 0)
	draw_rect(Rect2(corner - Vector2(3, 3), Vector2(view.size * STEP) + Vector2(4, 4)), Color(DARK, 0.42))
	var place := func(cell: Vector2i) -> Vector2: return corner + Vector2(cell - view.position) * STEP
	# Paths first: each joins the edges of two rooms, or runs off the window where the floor goes on.
	for cell: Vector2i in seen:
		var room: Dictionary = cells[cell]
		if not view.has_point(cell) or not (room["visited"] or room.get("revealed", false)):
			continue
		var middle: Vector2 = place.call(cell) + Vector2.ONE * floorf(TILE / 2.0)
		for direction: Vector2i in room["doors"]:
			var out := Vector2(direction)
			var from := middle + out * 8.0
			var path := Rect2(from, Vector2.ONE).expand(from + out * 4.0 + Vector2.ONE)
			var side := Vector2(absf(out.y), absf(out.x)) * 2.0
			draw_rect(path.grow_individual(side.x, side.y, side.x, side.y).grow(0), DARK)
			side /= 2.0
			draw_rect(path.grow_individual(side.x, side.y, side.x, side.y), PATH)
	var lit := fmod(_pulse, 1.2) < 0.8
	for cell: Vector2i in seen:
		if not view.has_point(cell):
			continue
		var room: Dictionary = cells[cell]
		var look := picture(room)
		var at: Vector2 = place.call(cell)
		var frame: Color = FRAMES.get(room["type"], PLAIN)
		var box := Rect2(at, Vector2(TILE, TILE))
		if look[1]:
			frame = frame.lerp(Color("332a58"), 0.72)
		elif not room["visited"]:
			frame = frame.darkened(0.25)
		if cell == current:
			frame = Color.WHITE if lit else Color("b9c4f0")
			draw_rect(box.grow(1), Color(frame, 0.35))
		draw_rect(box, DARK)
		draw_rect(box.grow(-1), frame)
		draw_rect(box.grow(-2), Color("2b2350") if room["visited"] and not look[1] else Color("1a1430"))
		_picture(look[0], look[1] and cell != current, at + Vector2(2, 2))
		if room["type"] == "chest" and not room["used"] and keys == 0:
			_picture("lock", false, at + Vector2(6, 6))


func _picture(id: String, dim: bool, at: Vector2) -> void:
	draw_texture_rect_region(SHEET, Rect2(at, Vector2(PICTURE, PICTURE)), Rect2(PICTURES.find(id) * PICTURE, PICTURE if dim else 0, PICTURE, PICTURE))
