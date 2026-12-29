extends "res://game/controls.gd"
## Arranging the touch buttons: drag one to move it, make the chosen one larger or smaller,
## or put all of them back.

signal closed

const KEYS: Array[String] = ["attack", "swap", "ability", "dodge", "stick"]
const NAMES := {"attack": "Attack", "swap": "Weapon", "ability": "Ability", "dodge": "Dash", "stick": "Stick"}
const SMALLEST := 0.7
const LARGEST := 1.6
## The bar at the top: smaller, larger, reset, done.
const BAR: Array[String] = ["-", "+", "RESET", "DONE"]
const WIDTHS := [34.0, 34.0, 66.0, 66.0]

var chosen_key := "attack"
var _dragging := -1
var _grab := Vector2.ZERO


func _ready() -> void:
	Edge.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_left = Meta.setting("left_handed")
	# Some weapon to show on its key.
	_weapon = SpriteLibrary.frame("gun-pistol") if SpriteLibrary.has("gun-pistol") else null
	_paid = true
	_cost = 1.0


func center_of(key: String) -> Vector2:
	match key:
		"attack":
			return _attack_center()
		"swap":
			return _swap_center()
		"ability":
			return _ability_center()
		"dodge":
			return _button_center()
	return _home()


func _size_of(key: String) -> float:
	return float(Meta.setting("stick_size")) if key == "stick" else _grow(key)


func bar_rect(i: int) -> Rect2:
	var total := 0.0
	for wide: float in WIDTHS:
		total += wide + 8
	var x := (size.x - total + 8) / 2
	for before in i:
		x += WIDTHS[before] + 8
	return Rect2(x, 30, WIDTHS[i], 24)


func _keep(key: String, value: Array) -> void:
	var all: Dictionary = Meta.setting("keys").duplicate(true)
	all[key] = value
	Meta.set_setting("keys", all)
	queue_redraw()


## Moves a button so that its middle lands on the point.
func move_key(key: String, to: Vector2) -> void:
	to = to.clamp(Vector2(20, 66), size - Vector2(20, 20))
	var tweak := _tweak(key)
	var by := to - center_of(key)
	_keep(key, [float(tweak[0]) + by.x, float(tweak[1]) + by.y, tweak[2]])


func resize_key(step: int) -> void:
	if chosen_key == "stick":
		Meta.set_setting("stick_size", clampf(float(Meta.setting("stick_size")) + step * 0.1, 0.0, 1.0))
		queue_redraw()
		return
	var tweak := _tweak(chosen_key)
	_keep(chosen_key, [tweak[0], tweak[1], clampf(snappedf(float(tweak[2]) + step * 0.1, 0.1), SMALLEST, LARGEST)])


func reset() -> void:
	Meta.set_setting("keys", {})
	Meta.set_setting("stick_size", Meta.DEFAULTS["stick_size"])
	queue_redraw()


func press(point: Vector2, finger := 0) -> void:
	for i in BAR.size():
		if bar_rect(i).grow(3).has_point(point):
			Sound.play("click")
			match i:
				0:
					resize_key(-1)
				1:
					resize_key(1)
				2:
					reset()
				3:
					closed.emit()
			return
	var best := 40.0
	for key: String in KEYS:
		var gap := point.distance_to(center_of(key))
		if gap < best:
			best = gap
			chosen_key = key
			_dragging = finger
			_grab = center_of(key) - point
	queue_redraw()


func _input(event: InputEvent) -> void:
	event = make_input_local(event)
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event.position, event.index)
		elif event.index == _dragging:
			_dragging = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _dragging:
		move_key(chosen_key, event.position + _grab)
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow_individual(position.x, 0, position.x, 0), Color("0b0816", 0.96))
	draw_string(FONT, Vector2(0, 20), "Drag a button to move it.  %s: %d%%" % [NAMES[chosen_key], roundi(_size_of(chosen_key) * 100)],
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color("aef4ff"))
	for i in BAR.size():
		var box := bar_rect(i)
		draw_rect(box, Color("34295f"))
		draw_rect(box.grow(-0.5), Color("6d5fae"), false, 1)
		draw_string(FONT, box.position + Vector2(0, 16), BAR[i], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, Color("ffe45e"))
	_draw_attack()
	_draw_swap()
	_draw_dodge()
	_draw_ability()
	# A floating stick hides until touched; here it has to be seen to be moved.
	var reach := _radius()
	_key(_home(), reach * 0.75, Color("171229", 0.45), Color("0b0816", 0.5), Color("34295f", 0.6))
	_key(_home(), reach * 0.34, Color("6d5fae", 0.85), Color("4b3f82"), Color("9a8cd6"))
	draw_arc(center_of(chosen_key), 30.0 * (1.0 if chosen_key == "stick" else _grow(chosen_key)), 0, TAU, 32, Color("ffe45e"), 1.5)
