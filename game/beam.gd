extends Node2D
## A shaft of gold over a legendary find, gone in a couple of seconds.

const TIME := 2.2
const GOLD := Color("ffa62e")

var _age := 0.0


func _ready() -> void:
	z_index = 4


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age >= TIME:
		queue_free()


func _draw() -> void:
	var grow := minf(_age / 0.15, 1.0)
	var fade := 1.0 - smoothstep(0.6, 1.0, _age / TIME)
	var tall := 220.0 * grow
	for layer: Array in [[20.0, 0.12], [12.0, 0.2], [6.0, 0.4], [2.0, 0.85]]:
		var wide: float = layer[0] * (1.0 + 0.15 * sin(_age * 14.0))
		draw_rect(Rect2(-wide / 2, -tall, wide, tall), Color(GOLD.lerp(Color.WHITE, layer[1]), layer[1] * fade))
	for i in 10:
		var up := fmod(_age * 46.0 + i * 23.0, 90.0)
		var side := sin(i * 2.4 + _age * 3.0) * 13.0
		draw_rect(Rect2(Vector2(side, -up).floor(), Vector2(2, 2)), Color(1.0, 0.92, 0.55, (1.0 - up / 90.0) * fade))
