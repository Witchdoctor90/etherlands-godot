extends Control
## The panel of the training room: which weapon is in the hands and what it deals.

signal changed(step: int)
signal left

const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const LINE := Color("0b0816")
const PANEL := Color("171229")
const EDGE := Color("34295f")
const WIDE := 220.0
## Damage a second is taken over this many seconds.
const WINDOW := 3.0

var _name := ""
var _rarity := Color.WHITE
var _blows: Array = []  # [time, amount]
var _time := 0.0
var _total := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [-1, 1, 0]:
		var key := Button.new()
		key.flat = true
		key.focus_mode = Control.FOCUS_NONE
		var offset: float = WIDE / 2 - 26 if side > 0 else -WIDE / 2
		key.set_anchors_preset(Control.PRESET_CENTER_TOP)
		if side == 0:
			key.offset_left = WIDE / 2 + 8
			key.offset_right = WIDE / 2 + 38
			key.pressed.connect(func() -> void: left.emit())
		else:
			key.offset_left = offset
			key.offset_right = offset + 26
			key.pressed.connect(func() -> void: changed.emit(side))
		key.offset_top = 4
		key.offset_bottom = 34
		add_child(key)


func show_weapon(title: String, rarity: Color) -> void:
	_name = title
	_rarity = rarity
	_blows.clear()
	_total = 0.0
	queue_redraw()


func add(amount: float, delta: float) -> void:
	_time += delta
	if amount > 0:
		_blows.append([_time, amount])
		_total += amount
	while not _blows.is_empty() and _blows[0][0] < _time - WINDOW:
		_blows.pop_front()
	queue_redraw()


func per_second() -> float:
	if _blows.is_empty():
		return 0.0
	var sum := 0.0
	for blow: Array in _blows:
		sum += blow[1]
	# A single blow counts over a whole second, not over its instant.
	return sum / clampf(_time - float(_blows[0][0]) + 1.0, 1.0, WINDOW)


func _box(area: Rect2) -> void:
	draw_rect(area.grow_individual(2, 0, 2, 0), LINE)
	draw_rect(area.grow_individual(0, 2, 0, 2), LINE)
	draw_rect(area, PANEL)
	draw_rect(area.grow(-0.5), EDGE, false, 1)


func _words(y: float, text: String, points: int, color: Color) -> void:
	var from := Vector2(size.x / 2 - 80, y)
	draw_string_outline(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, 160, points, 3, LINE)
	draw_string(FONT, from, text, HORIZONTAL_ALIGNMENT_CENTER, 160, points, color)


func _draw() -> void:
	var middle := size.x / 2
	_box(Rect2(middle - WIDE / 2, 4, WIDE, 30))
	_words(17, _name, 10, _rarity)
	_words(29, "%d / s      total %d" % [roundi(per_second()), roundi(_total)], 9, Color("aef4ff"))
	for side in [-1, 1]:
		var at := Vector2(middle + side * (WIDE / 2 - 13), 19)
		draw_colored_polygon(PackedVector2Array([at + Vector2(6 * side, 0), at + Vector2(-4 * side, -7), at + Vector2(-4 * side, 7)]), Color("ffe45e"))
	var close := Rect2(middle + WIDE / 2 + 8, 6, 28, 26)
	_box(close)
	for way in [1, -1]:
		draw_line(close.get_center() + Vector2(-6, -6 * way), close.get_center() + Vector2(6, 6 * way), Color("ff5c6c"), 3.0)
