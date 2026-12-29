extends RefCounted
## How far the panels keep from the sides of an iPhone: its corners are round and it has a
## cutout. Everywhere else the game goes to the very edge.

## Tests put their own number here.
static var forced := -1.0


## In the units of the viewport, the same on both sides.
static func inset(viewport: Viewport) -> float:
	if forced >= 0:
		return forced
	if OS.get_name() != "iOS":
		return 0.0
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var cut := maxf(safe.position.x, window.x - safe.end.x)
	# The system asks for room for the whole cutout, but it is only as tall as the middle of
	# the side; half of that room is enough to clear the corners.
	return ceilf(clampf(cut / window.x, 0.0, 0.1) * viewport.get_visible_rect().size.x / 2)


## Fills the screen between the insets.
static func fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var side := inset(control.get_viewport())
	control.offset_left = side
	control.offset_right = -side
