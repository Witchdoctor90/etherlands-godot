extends Control
## Rooms seen so far and their neighbours, using the pack's minimap tiles.

const STEP := 13
const ICONS := {"mini": "map-room-mini", "boss": "map-room-boss", "chest": "map-room-treasure",
	"merchant": "map-room-shop", "mystic": "map-room-mystic", "oracle": "map-room-shrine", "start": "map-room-start",
	"secret": "map-room-secret", "altar": "map-room-trap", "smith": "map-room-shop", "alchemist": "map-room-heal", "captive": "map-room-key"}

var cells: Dictionary = {}
var current := Vector2i.ZERO
var keys := 0
## Junction shapes by the sides that are open: 1 up, 2 right, 4 down, 8 left.
const JUNCTIONS := {3: "map-co-ne", 9: "map-co-nw", 6: "map-co-se", 12: "map-co-sw", 11: "map-co-tn", 14: "map-co-ts",
	7: "map-co-cross", 13: "map-co-cross", 15: "map-co-cross", 10: "map-co-h", 5: "map-co-v"}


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
			var next: Dictionary = cells[cell + direction]
			if next["type"] == "chest" and not next["used"] and keys == 0:
				id = "map-co-lock"
			elif next["type"] in ["mystic", "secret", "mini", "boss"]:
				id = "map-co-door"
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
		if id == "map-room-cleared" and room["type"] in ["mini", "boss"]:
			id = "map-room-exit"
		elif id in ["map-room-mini", "map-room-boss"] and room["cleared"]:
			id = "map-room-exit"
		elif id == "map-room-normal" and room.get("traps", false):
			id = "map-room-trap"
		draw_texture(SpriteLibrary.frame(id), where - Vector2(6, 6))
		# A room revealed by a scroll shows which way it leads.
		if id == "map-room-unknown" and room.get("revealed", false):
			var mask := 0
			for direction: Vector2i in room["doors"]:
				mask |= 1 << [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT].find(direction)
			if JUNCTIONS.has(mask):
				draw_texture(SpriteLibrary.frame(JUNCTIONS[mask]), where - Vector2(6, 6))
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
		elif room["type"] == "secret" and not room["visited"]:
			mark = "map-mk-ping"
		if mark != "":
			draw_texture(SpriteLibrary.frame(mark), where - SpriteLibrary.frame(mark).get_size() / 2)
