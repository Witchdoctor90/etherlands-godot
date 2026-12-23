extends Node2D
## A split in a wall with light behind it: a hint for whoever looks.

var _age := 0.0
var worn := false


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	# Around the middle of a wall tile; the origin is at its lower edge.
	var main := PackedVector2Array([Vector2(-1, -15), Vector2(2, -11), Vector2(-2, -8), Vector2(1, -5), Vector2(-1, -1)])
	var branches := [PackedVector2Array([Vector2(2, -11), Vector2(6, -13)]), PackedVector2Array([Vector2(-2, -8), Vector2(-6, -6), Vector2(-7, -3)])]
	if worn:
		branches.append(PackedVector2Array([Vector2(1, -5), Vector2(6, -3), Vector2(7, -7)]))
	var glow := 0.55 + 0.45 * sin(_age * 3.0)
	for line: PackedVector2Array in [main] + branches:
		draw_polyline(line, Color("0b0816"), 3.0)
		draw_polyline(line, Color(1.0, 0.8, 0.35, glow), 1.0)
	if fmod(_age, 1.8) < 0.3:
		draw_rect(Rect2(3, -10, 1, 3), Color.WHITE)
		draw_rect(Rect2(2, -9, 3, 1), Color.WHITE)
