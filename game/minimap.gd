extends Control
## Rooms seen so far and their neighbours, using the pack's minimap tiles.

const STEP := 13
const ICONS := {"mini": "map-room-mini", "boss": "map-room-boss", "chest": "map-room-treasure",
	"merchant": "map-room-shop", "mystic": "map-room-mystic", "oracle": "map-room-shrine", "start": "map-room-start",
	"secret": "map-room-secret", "smith": "map-room-shop", "alchemist": "map-room-heal", "captive": "map-room-key"}

var cells: Dictionary = {}
var current := Vector2i.ZERO


func show_map(map: Dictionary, at: Vector2i) -> void:
	cells = map
	current = at
	queue_redraw()


func _draw() -> void:
	var known := {}
	for cell: Vector2i in cells:
		if cells[cell]["visited"]:
			known[cell] = true
			for direction: Vector2i in cells[cell]["doors"]:
				known[cell + direction] = true
	# Paths first, so the room tiles lie over their ends.
	for cell: Vector2i in known:
		if not cells[cell]["visited"]:
			continue
		var doors: Array = cells[cell]["doors"]
		for direction: Vector2i in doors:
			var id := "map-co-h" if direction.y == 0 else "map-co-v"
			draw_texture(SpriteLibrary.frame(id), (Vector2(cell - current) + Vector2(direction) * 0.5) * STEP - Vector2(8, 8))
	for cell: Vector2i in known:
		var room: Dictionary = cells[cell]
		var id := "map-room-unknown"
		if cell == current:
			id = "map-room-current"
		elif ICONS.has(room["type"]):
			id = ICONS[room["type"]]
		elif room["visited"]:
			id = "map-room-cleared" if room["cleared"] else "map-room-normal"
		var where := Vector2(cell - current) * STEP
		draw_texture(SpriteLibrary.frame(id), where - Vector2(6, 6))
		var mark := ""
		if cell == current:
			mark = "map-mk-player"
		elif room["visited"] and room["type"] == "chest" and not room["used"]:
			mark = "map-mk-chest"
		elif room["visited"] and room["type"] in ["captive", "smith", "alchemist"]:
			mark = "map-mk-npc"
		elif room["type"] in ["mini", "boss"] and not room["cleared"]:
			mark = "map-mk-boss"
		elif room["type"] == "fight" and room["visited"] and not room["cleared"]:
			mark = "map-mk-enemy"
		if mark != "":
			draw_texture(SpriteLibrary.frame(mark), where - SpriteLibrary.frame(mark).get_size() / 2)
