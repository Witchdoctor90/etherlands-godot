extends Node2D
## A drawn blow of the guard: a strip of the pack that first warns and then bites, on the frames
## that show the bite. What hurts is what is seen: a circle under the drawing, or the drawing
## itself, cell by cell (data/final_masks.json).

## strip: [frames that only warn, last harmful frame, frames a second, what of it hurts, its size].
## "disc" is a flat ellipse at the foot of the drawing (half width, half height); "mask" the picture.
const KINDS := {
	"pillar": {"sprite": "fx-pillar", "bite": [3, 6], "warn": 0.85, "fps": 12.0, "disc": Vector2(20, 13), "foot": 16.0},
	"feather": {"sprite": "fx-feather", "bite": [4, 5], "warn": 0.7, "fps": 13.0, "disc": Vector2(13, 9), "foot": 7.0},
	"grab": {"sprite": "fx-hands-floor", "bite": [4, 7], "warn": 0.75, "fps": 11.0, "disc": Vector2(21, 11), "foot": 16.0},
	"slap": {"sprite": "fx-hands-slap", "bite": [6, 7], "warn": 0.45, "fps": 10.0, "disc": Vector2(20, 12), "foot": 16.0, "at": Vector2(-25, 0)},
	"arm": {"sprite": "fx-hands-wall", "bite": [4, 7], "warn": 0.8, "fps": 11.0, "box": Rect2(-71, -13, 120, 26)},
	"reach": {"sprite": "fx-hands-wall-top", "bite": [4, 7], "warn": 0.85, "fps": 11.0, "box": Rect2(-13, -71, 26, 120)},
	"talon": {"sprite": "fx-ui-hand-tell", "strips": [["fx-ui-hand-tell", 4], ["fx-ui-hand-hit", 3], ["fx-ui-hand-hold", 4], ["fx-ui-hand-out", 4]],
		"bite": [4, 6], "warn": 0.95, "fps": 10.0, "disc": Vector2(56, 18), "foot": 16.0},
	"cage": {"sprite": "fx-ribs-back", "over": "fx-ribs-front", "bite": [9, 10], "warn": 0.55, "fps": 8.0, "disc": Vector2(72, 32), "foot": 66.0, "warned": 5},
	"echo": {"sprite": "fx-echo-warn", "bite": [6, 6], "warn": 0.42, "fps": 11.0, "disc": Vector2(33, 16), "foot": 22.0, "warned": 6},
	"ghost": {"sprite": "fx-final-ghosthero", "bite": [8, 9], "warn": 0.6, "fps": 11.0, "box": Rect2(-68, -6, 142, 36), "warned": 6},
	"cuts1": {"sprite": "fx-cuts-1", "bite": [2, 4], "warn": 1.05, "fps": 4.2, "mask": true, "warned": 2},
	"cuts2": {"sprite": "fx-cuts-2", "bite": [2, 4], "warn": 1.05, "fps": 4.2, "mask": true, "warned": 2},
	"cuts3": {"sprite": "fx-cuts-3", "bite": [2, 4], "warn": 1.05, "fps": 4.2, "mask": true, "warned": 2},
	"halo-in": {"sprite": "fx-halo-in", "bite": [1, 7], "warn": 0.8, "fps": 5.5, "mask": true, "warned": 1},
	"halo-out": {"sprite": "fx-halo-out", "bite": [1, 7], "warn": 0.7, "fps": 6.0, "mask": true, "warned": 1},
	"crush": {"sprite": "fx-crush", "bite": [9, 11], "warn": 1.35, "fps": 10.0, "mask": true, "warned": 8},
	"mirror": {"sprite": "fx-mirror", "bite": [6, 7], "warn": 0.95, "fps": 8.0, "mask": true, "warned": 5, "twin": true},
}
## The spiral runs through three strips and turns until its time is up.
const SPIRAL := [["fx-orbs-warn", 0.8], ["fx-orbs-start", 1.2], ["fx-orbs-loop", 0.0], ["fx-orbs-end", 0.8]]
const CELL := 4.0

static var _masks: Dictionary = {}

var kind := "pillar"
var damage := 10.0
var by := ""
## How long the spiral keeps turning.
var hold := 3.2
var flipped := false
## Seconds before it begins.
var delay := 0.0
## Shorter warnings for a guard in a hurry.
var tempo := 1.0
var sound := ""
var struck := false
## Drawn by someone else: a limb that strikes with it.
var quiet := false
var _age := 0.0
var _over: Node2D


static func masks() -> Dictionary:
	if _masks.is_empty():
		_masks = JSON.parse_string(FileAccess.get_file_as_string("res://data/final_masks.json"))
	return _masks


## Whether a point, told from the middle of the drawing in its own pixels, lies on what bites.
static func bites(sprite: String, frame: int, point: Vector2) -> bool:
	var strip: Dictionary = masks()["strips"][sprite]
	if not strip.has(str(frame)):
		return false
	var data := SpriteLibrary.entry(sprite)
	var cell := ((point + Vector2(data["width"], data["height"]) / 2.0) / CELL).floor()
	var rows: Array = strip[str(frame)]
	return cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < String(rows[0]).length() and rows[int(cell.y)][int(cell.x)] == "1"


func _ready() -> void:
	z_index = -1 if kind in ["halo-in", "halo-out", "spiral", "mirror", "crush"] else 0
	if kind.begins_with("cuts"):
		z_index = 6
	if kind != "spiral" and KINDS[kind].has("over"):
		# The near bars of the cage stand before whoever is in it.
		_over = Node2D.new()
		_over.z_index = 1
		_over.draw.connect(func() -> void: _paint(_over, KINDS[kind]["over"]))
		add_child(_over)
	queue_redraw()


## A blow drawn over several strips counts its frames through all of them: which strip, and which of its frames.
static func strip(row: Dictionary, frame: int) -> Array:
	for part: Array in row.get("strips", []):
		if frame < part[1]:
			return part.slice(0, 1) + [frame]
		frame -= part[1]
	return [row["sprite"], frame]


static func count(row: Dictionary) -> int:
	if row.has("strips"):
		return row["strips"].reduce(func(sum: int, part: Array) -> int: return sum + part[1], 0)
	return int(SpriteLibrary.entry(row["sprite"])["frames"])


func look() -> Dictionary:
	return KINDS[kind]


## The strip and the frame of it on show now; frame -1 once it is over.
func moment() -> Array:
	var at := _age - delay
	if at < 0:
		return ["", -1]
	if kind == "spiral":
		for part: Array in SPIRAL:
			var data := SpriteLibrary.entry(part[0])
			var long: float = part[1] if part[1] > 0 else hold
			if at < long:
				var frame := int(at * data["fps"]) % int(data["frames"]) if part[1] == 0 else int(at / long * data["frames"])
				return [part[0], frame]
			at -= long
		return ["", -1]
	var row := look()
	var warned: int = row.get("warned", row["bite"][0])
	var warn: float = row["warn"] / tempo
	if at < warn:
		return [row["sprite"], int(at / warn * warned)]
	var frame := warned + int((at - warn) * row["fps"] * minf(tempo, 1.25))
	return [row["sprite"], frame if frame < count(row) else -1]


func contains(point: Vector2, now: Array) -> bool:
	var off := (point - position) / scale
	if flipped:
		off.x = -off.x
	if kind == "spiral":
		return now[0] in ["fx-orbs-start", "fx-orbs-loop"] and bites(now[0], now[1], off)
	var row := look()
	if now[1] < row["bite"][0] or now[1] > row["bite"][1]:
		return false
	if row.has("mask"):
		if row.has("twin"):
			# The left half is drawn; the right one is its mirror. They meet at the middle.
			var half: float = SpriteLibrary.entry(row["sprite"])["width"] / 2.0
			off.x = -absf(off.x) + half
		return bites(row["sprite"], now[1], off)
	if row.has("box"):
		return (row["box"] as Rect2).has_point(off)
	return (off / (row["disc"] as Vector2)).length() <= 1.0


## Returns false once it is over.
func step(delta: float, hero: Node2D) -> bool:
	_age += delta
	var now := moment()
	if now[1] < 0:
		return _age < delay
	queue_redraw()
	if _over:
		_over.queue_redraw()
	if not struck and kind != "spiral" and now[1] >= look()["bite"][0]:
		struck = true
	if contains(hero.position, now):
		hero.hurt(damage, by)
	return true


func _draw() -> void:
	var now := moment()
	if now[1] >= 0 and not quiet:
		_paint(self, now[0])


func _paint(on: Node2D, sprite: String) -> void:
	var frame: int = moment()[1]
	if frame < 0:
		return
	var picture := SpriteLibrary.frame(sprite, frame)
	var size := picture.get_size()
	var corner := -size / 2.0
	var row: Dictionary = {} if kind == "spiral" else look()
	if row.has("foot"):
		corner = Vector2(-size.x / 2.0, float(row["foot"]) - size.y) + row.get("at", Vector2.ZERO)
	if row.has("twin"):
		on.draw_texture(picture, Vector2(-size.x, -size.y / 2.0))
		on.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		on.draw_texture(picture, Vector2(-size.x, -size.y / 2.0))
		on.draw_set_transform(Vector2.ZERO)
		return
	if flipped:
		on.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	on.draw_texture(picture, corner)
	if flipped:
		on.draw_set_transform(Vector2.ZERO)
