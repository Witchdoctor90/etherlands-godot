extends Node2D
## One blow on screen: the area of shapes.gd, swept open and faded.

const SHADER := preload("res://game/swing.gdshader")
const KINDS := {"sector": 0, "band": 1, "line": 2, "circle": 3}
const TIME := 0.2

var _reach := 0.0


## "back" sweeps the other way, as the second hit of a combo does.
func setup(shape: Dictionary, aim: Vector2, color: Color, back := false) -> void:
	_reach = shape["reach"]
	rotation = aim.angle()
	z_index = 3
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("shape", KINDS[shape["shape"]])
	paint.set_shader_parameter("reach", _reach)
	paint.set_shader_parameter("half_angle", shape["half"])
	paint.set_shader_parameter("size", shape["size"])
	paint.set_shader_parameter("turn", -1.0 if back else 1.0)
	paint.set_shader_parameter("color", color)
	# Set before the tween: a parameter never written has no value to animate.
	paint.set_shader_parameter("progress", 0.05)
	material = paint


func _ready() -> void:
	var sweep := create_tween()
	sweep.tween_property(material, "shader_parameter/progress", 1.0, TIME).from(0.05)
	sweep.tween_callback(queue_free)


func _draw() -> void:
	draw_rect(Rect2(-_reach - 2, -_reach - 2, _reach * 2 + 4, _reach * 2 + 4), Color.WHITE)
