extends RefCounted
## The framed panel of the pack's pop-ups, for what is drawn over a fight: a thick
## coloured border with cut corners, a title bar and a bevel.

const TITLE_FONT := preload("res://assets/fonts/press-start-2p-latin-400-normal.woff2")
const FACE := Color(0.137, 0.106, 0.251)
const BAR := Color(0.204, 0.161, 0.373)
const SHADE := Color(0.09, 0.071, 0.161)
const TITLE := Color("aef4ff")
const BAR_HEIGHT := 18.0


## Draws the panel and its title; the body begins under BAR_HEIGHT.
static func draw(on: CanvasItem, area: Rect2, title: String, accent: Color, alpha := 1.0) -> void:
	var edge := Color(accent, alpha)
	on.draw_rect(area.grow_individual(3, 0, 3, 0), edge)
	on.draw_rect(area.grow_individual(0, 3, 0, 3), edge)
	on.draw_rect(area, Color(FACE, alpha))
	on.draw_rect(Rect2(area.position, Vector2(area.size.x, BAR_HEIGHT)), Color(BAR, alpha))
	on.draw_rect(Rect2(area.position.x, area.position.y + BAR_HEIGHT - 3, area.size.x, 3), Color(SHADE, alpha))
	on.draw_rect(Rect2(area.position.x, area.end.y - 3, area.size.x, 3), Color(SHADE, alpha))
	on.draw_rect(Rect2(area.end.x - 3, area.position.y + BAR_HEIGHT, 3, area.size.y - BAR_HEIGHT), Color(SHADE, alpha))
	on.draw_rect(Rect2(area.position.x, area.position.y + BAR_HEIGHT, 3, area.size.y - BAR_HEIGHT - 3), Color(BAR, alpha))
	on.draw_string(TITLE_FONT, area.position + Vector2(10, 12), title, HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 20, 8, Color(TITLE, alpha))
