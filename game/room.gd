extends Node2D
## One walled room drawn from the tile sprites.

const TILE := 16
const COLUMNS := 30
const ROWS := 18

var _cells: Array[Texture2D] = []


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var textures := {}
	for id in ["floor-a", "floor-b", "floor-c", "wall-top", "wall-face", "wall-torch"]:
		textures[id] = SpriteLibrary.frame(id)
	for y in ROWS:
		for x in COLUMNS:
			var roll := random.randf()
			var id := "floor-b" if roll < 0.04 else "floor-c" if roll < 0.07 else "floor-a"
			if y == 0:
				id = "wall-torch" if x % 6 == 3 else "wall-face"
			elif x == 0 or x == COLUMNS - 1 or y == ROWS - 1:
				id = "wall-top"
			_cells.append(textures[id])
	_wall(Rect2(0, 0, COLUMNS * TILE, TILE))
	_wall(Rect2(0, (ROWS - 1) * TILE, COLUMNS * TILE, TILE))
	_wall(Rect2(0, 0, TILE, ROWS * TILE))
	_wall(Rect2((COLUMNS - 1) * TILE, 0, TILE, ROWS * TILE))


func inner() -> Rect2:
	return Rect2(TILE, TILE, (COLUMNS - 2) * TILE, (ROWS - 2) * TILE)


func pixel_size() -> Vector2i:
	return Vector2i(COLUMNS * TILE, ROWS * TILE)


func _wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	body.position = rect.get_center()
	body.add_child(shape)
	add_child(body)


func _draw() -> void:
	for i in _cells.size():
		draw_texture(_cells[i], Vector2(i % COLUMNS, i / COLUMNS) * TILE)
