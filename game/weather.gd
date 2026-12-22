extends Control
## The weather sprite of a biome, tiled over the whole screen.

const Meta := preload("res://game/meta.gd")

var sprite := ""
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	# Fog covers whole tiles, so it stays fainter than falling things.
	modulate.a = 0.25 if sprite == "fx-wx-fog" else 0.6
	_time += delta
	queue_redraw()


func _draw() -> void:
	var quality := int(Meta.setting("quality"))
	if sprite == "" or quality == 0 or (quality == 1 and sprite == "fx-wx-fog"):
		return
	var data := SpriteLibrary.entry(sprite)
	var frame := SpriteLibrary.frame(sprite, int(_time * data["fps"]) % int(data["frames"]))
	for y in ceili(size.y / data["height"]):
		for x in ceili(size.x / data["width"]):
			draw_texture(frame, Vector2(x * data["width"], y * data["height"]))
