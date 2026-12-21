extends SceneTree
## Lets a simple bot play for a while; saves screenshots when a window exists.

var _game: Node
var _frame := 0


func _initialize() -> void:
	_game = load("res://scenes/game.tscn").instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_frame += 1
	var angle := _frame / 40.0
	_game._controls.direction = Vector2.from_angle(angle)
	if _frame == 330 and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("/tmp/shot_game.png")
	if _frame >= 900:
		print("wave=%d kills=%d hp=%d" % [_game._wave, _game._kills, _game._hero.hp])
		return true
	return false
