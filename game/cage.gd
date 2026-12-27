extends Node2D
## The cage a prisoner waits in: bars in front of them, which rise away once unlocked.
## Drawn here, since the pack's cage is too small to hold anyone.

const DARK := Color("#0b0816")
const IRON := Color("#4f586e")
const SHINE := Color("#8591ab")
const LOCK := Color("#f4ecd2")

## 0 is shut; 1 is fully raised and gone.
var lift := 0.0:
	set(value):
		lift = value
		queue_redraw()


func open() -> void:
	create_tween().tween_property(self, "lift", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func _draw() -> void:
	# The floor plate stays where the cage stood.
	_block(Rect2(-22, 1, 44, 4))
	if lift >= 1.0:
		return
	var rise := Vector2(0, -roundf(lift * 24.0))
	var fade := Color(1, 1, 1, clampf(1.0 - lift, 0.0, 1.0))
	for x in [-21, -13, -5, 2, 10, 18]:
		draw_rect(Rect2(Vector2(x, -44) + rise, Vector2(3, 45)), DARK * fade)
		draw_rect(Rect2(Vector2(x + 1, -44) + rise, Vector2(1, 45)), SHINE * fade)
	_block(Rect2(Vector2(-22, -47) + rise, Vector2(44, 4)), fade)
	_block(Rect2(Vector2(-3, -18) + rise, Vector2(6, 5)), fade, LOCK)


func _block(box: Rect2, fade := Color.WHITE, face := IRON) -> void:
	draw_rect(box, DARK * fade)
	draw_rect(box.grow(-1), face * fade)
	draw_rect(Rect2(box.position + Vector2(1, 1), Vector2(box.size.x - 2, 1)), (SHINE if face == IRON else face) * fade)
