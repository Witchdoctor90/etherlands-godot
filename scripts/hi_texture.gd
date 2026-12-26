class_name HiTexture extends Texture2D
## A frame of dense art, seen by the game at its size in the world. It lives on a packed
## sheet with its empty borders cut away; every draw puts the pixels back where they were.
## Everything that draws a Texture2D through the canvas can draw it, but get_image() cannot
## read it (picture() does), and nine-patches and particles cannot use it.

var sheet: Texture2D
## Where the frame lies on the sheet, in its pixels.
var source := Rect2()
## Where that piece belongs on the canvas, in world pixels.
var placed := Rect2()
var canvas := Vector2i.ONE
## Pixels of art to one pixel of the world.
var density := 1.0


## The pixels of the frame as they lie on the sheet.
func picture() -> Image:
	var image := sheet.get_image()
	if image.is_compressed():
		image.decompress()
	return image.get_region(Rect2i(source))


func _get_width() -> int:
	return canvas.x


func _get_height() -> int:
	return canvas.y


func _has_alpha() -> bool:
	return true


func _draw(to_item: RID, pos: Vector2, modulate: Color, transpose: bool) -> void:
	_paint(to_item, Rect2(pos, canvas), Rect2(Vector2.ZERO, canvas), modulate, transpose, false)


func _draw_rect(to_item: RID, rect: Rect2, _tile: bool, modulate: Color, transpose: bool) -> void:
	_paint(to_item, rect, Rect2(Vector2.ZERO, canvas), modulate, transpose, false)


func _draw_rect_region(to_item: RID, rect: Rect2, src_rect: Rect2, modulate: Color, transpose: bool, clip_uv: bool) -> void:
	_paint(to_item, rect, src_rect, modulate, transpose, clip_uv)


func _paint(to_item: RID, rect: Rect2, asked: Rect2, modulate: Color, transpose: bool, clip_uv: bool) -> void:
	# The whole canvas takes the margins round it along; a part of it is cut out exactly.
	var whole := asked == Rect2(Vector2.ZERO, canvas)
	var seen := placed if whole else asked.intersection(placed)
	if seen.size.x <= 0 or seen.size.y <= 0 or asked.size.x == 0 or asked.size.y == 0:
		return
	var scale := rect.size.abs() / asked.size.abs()
	var from := seen.position - asked.position
	# A negative size asks for a mirror image: the cut borders swap sides with it.
	if rect.size.x < 0:
		from.x = asked.size.x - from.x - seen.size.x
	if rect.size.y < 0:
		from.y = asked.size.y - from.y - seen.size.y
	var to := Rect2(rect.position + from * scale, seen.size * scale * rect.size.sign())
	var pixels := Rect2(source.position + (seen.position - placed.position) * density, seen.size * density)
	RenderingServer.canvas_item_add_texture_rect_region(to_item, to, sheet.get_rid(), pixels, modulate, transpose, clip_uv)
