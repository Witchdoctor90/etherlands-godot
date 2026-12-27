extends ColorRect
## Someone in the story takes a shard: it flies into the chest, light fills the figure,
## and the shape grows into the boss it became. Two strips on canvases of one size are enough.
##   {"change": ["boss-lich-peace-idle", "boss-lich-idle"], "at": [0.5, 0.95], "scale": 1.2, "in": 1.0}
## "in" is the second at which the shard is in.

const SHARD := "fx-shard-32"
## Turns the blue shard of the pack into one of the Heart as the story paints it.
const PINK := Color(1.9, 0.55, 0.95)
## The shard's way, and then start and end of: the light fills, the shape grows, the light leaves.
const FLIGHT := 0.8
const FILL := Vector2(0.0, 0.4)
const GROW := Vector2(0.3, 0.85)
const SHOW := Vector2(0.8, 1.35)

var _layer: Dictionary
var _shard := Sprite2D.new()
var _heart := Vector2.ZERO


func setup(layer: Dictionary) -> void:
	_layer = layer
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = preload("res://game/story_change.gdshader")
	var sheet := SpriteLibrary.entry(layer["change"][0])
	size = Vector2(sheet["width"], sheet["height"])
	scale = Vector2.ONE * float(layer["scale"])
	for i in 2:
		var side: String = ["a", "b"][i]
		var frame: HiTexture = SpriteLibrary.frame(layer["change"][i], 0)
		var box := Rect2(frame.placed.position * frame.density, frame.source.size)
		var heart := box.position + box.size * Vector2(0.5, 0.42)
		material.set_shader_parameter("box_" + side, _four(box))
		material.set_shader_parameter("heart_" + side, heart)
		if i == 0:
			_heart = heart / frame.density
			material.set_shader_parameter("art", size * frame.density)
	_shard.scale = Vector2.ONE * 0.8
	_shard.modulate = PINK
	add_child(_shard)


func step(time: float, picture: Vector2) -> void:
	position = Vector2(_layer["at"][0], _layer["at"][1]) * picture - Vector2(size.x / 2, size.y) * scale
	var since := time - float(_layer["in"])
	for i in 2:
		var strip := SpriteLibrary.entry(_layer["change"][i])
		var frame: HiTexture = SpriteLibrary.frame(_layer["change"][i], int(time * float(strip["fps"])) % int(strip["frames"]))
		var side: String = ["a", "b"][i]
		material.set_shader_parameter("sheet_" + side, frame.sheet)
		material.set_shader_parameter("from_" + side, _four(frame.source))
		material.set_shader_parameter("put_" + side, _four(Rect2(frame.placed.position * frame.density, frame.source.size)))
	material.set_shader_parameter("fill", clampf(inverse_lerp(FILL.x, FILL.y, since), 0.0, 1.0))
	material.set_shader_parameter("grow", smoothstep(GROW.x, GROW.y, since))
	material.set_shader_parameter("show", clampf(inverse_lerp(SHOW.x, SHOW.y, since), 0.0, 1.0))
	material.set_shader_parameter("clock", time)
	var way := clampf(1.0 + since / FLIGHT, 0.0, 1.0)
	_shard.visible = way > 0.0 and since < 0.05
	_shard.texture = SpriteLibrary.frame(SHARD, int(time * 10.0) % int(SpriteLibrary.entry(SHARD)["frames"]))
	_shard.position = (_heart + Vector2(46, -78)).lerp(_heart, way * way)


static func _four(area: Rect2) -> Vector4:
	return Vector4(area.position.x, area.position.y, area.size.x, area.size.y)
