extends Control
## Full screen pictures of the pack: tinted edges, flashes and floor transitions.

var _vignette := ""
var _flash := ""
var _flash_time := 0.0
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The edge tint that stays while its cause lasts; "" removes it.
func tint(sprite: String) -> void:
	_vignette = sprite


func flash(sprite: String) -> void:
	_flash = sprite
	_flash_time = 0.0


func _process(delta: float) -> void:
	_time += delta
	_flash_time += delta
	if _flash != "":
		var data := SpriteLibrary.entry(_flash)
		if _flash_time * data["fps"] >= data["frames"]:
			_flash = ""
	queue_redraw()


func _draw() -> void:
	if _vignette != "":
		var data := SpriteLibrary.entry(_vignette)
		draw_texture_rect(SpriteLibrary.frame(_vignette, int(_time * data["fps"]) % int(data["frames"])), Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.45))
	if _flash != "":
		var data := SpriteLibrary.entry(_flash)
		draw_texture_rect(SpriteLibrary.frame(_flash, int(_flash_time * data["fps"])), Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.2 if _flash == "fx-flash-damage" else 0.3 if _flash == "fx-crack" else 0.6))
