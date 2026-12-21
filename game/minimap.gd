extends Control
## Rooms seen so far and their neighbours, using the pack's minimap tiles.

const STEP := 13
const ICONS := {"mini": "map-room-mini", "boss": "map-room-boss", "chest": "map-room-treasure",
	"merchant": "map-room-shop", "mystic": "map-room-mystic", "oracle": "map-room-shrine", "start": "map-room-start"}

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
	for cell: Vector2i in known:
		var room: Dictionary = cells[cell]
		var id := "map-room-unknown"
		if cell == current:
			id = "map-room-current"
		elif ICONS.has(room["type"]):
			id = ICONS[room["type"]]
		elif room["visited"]:
			id = "map-room-cleared" if room["cleared"] else "map-room-normal"
		draw_texture(SpriteLibrary.frame(id), Vector2(cell - current) * STEP - Vector2(6, 6))
