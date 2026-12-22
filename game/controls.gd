extends Control
## Touch controls: a floating stick on the left half; attack, ability and dodge buttons
## bottom right. Desktop: WASD or arrows to move, J to attack, Space to dodge, E for the
## ability, Q to take or change the weapon.

signal dodge_pressed
signal ability_pressed
## Takes the weapon at the feet, or changes to the other one.
signal swap_pressed

const STICK_RADIUS := 34.0
const Meta := preload("res://game/meta.gd")
const ICONS := preload("res://assets/design/fd8bcbfd.png")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const BUTTON_RADIUS := 24.0
const ATTACK_RADIUS := 34.0
## A quick tap still counts if the weapon gets ready within this time.
const TAP_TIME := 0.2

var direction := Vector2.ZERO
## Holds the attack down from code (tests).
var held := false
var _fire_finger := -1
var _tap_left := 0.0
var _other: Texture2D
var _taking := false
var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _ability := ""
var _wait := 0.0
var _affordable := true
var _left := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _radius() -> float:
	return STICK_RADIUS * (0.6 + 0.6 * float(Meta.setting("stick_size")))


func _home() -> Vector2:
	return Vector2(size.x - 70 if _left else 70.0, size.y - 66)


func move_vector() -> Vector2:
	var keys := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	keys += Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return keys.limit_length() if keys != Vector2.ZERO else direction


## True while the attack button (or J) is down.
func attacking(delta: float) -> bool:
	_tap_left -= delta
	return held or _fire_finger != -1 or _tap_left > 0 or Input.is_physical_key_pressed(KEY_J)


## What the swap button shows: the weapon at the feet, or the one on the back.
func set_swap(picture: Texture2D, taking: bool) -> void:
	_other = picture
	_taking = taking
	queue_redraw()


func set_ability(title: String, wait: float, affordable: bool) -> void:
	_left = Meta.setting("left_handed")
	_ability = title
	_wait = wait
	_affordable = affordable
	queue_redraw()


func release() -> void:
	_finger = -1
	_fire_finger = -1
	_tap_left = 0.0
	direction = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	_left = Meta.setting("left_handed")
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.distance_to(_attack_center()) <= ATTACK_RADIUS:
			_fire_finger = event.index
			_tap_left = TAP_TIME
			queue_redraw()
		elif not event.pressed and event.index == _fire_finger:
			_fire_finger = -1
			queue_redraw()
		elif event.pressed and event.position.distance_to(_swap_center()) <= BUTTON_RADIUS:
			swap_pressed.emit()
		elif event.pressed and event.position.distance_to(_button_center()) <= BUTTON_RADIUS:
			dodge_pressed.emit()
		elif event.pressed and event.position.distance_to(_ability_center()) <= BUTTON_RADIUS:
			ability_pressed.emit()
		elif event.pressed and _finger == -1 and (event.position.x > size.x * 0.5) == _left:
			_finger = event.index
			_origin = event.position if Meta.setting("float_stick") else _home()
			_knob = _origin
			queue_redraw()
		elif not event.pressed and event.index == _finger:
			_finger = -1
			direction = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == _finger:
		var offset: Vector2 = (event.position - _origin).limit_length(_radius())
		_knob = _origin + offset
		direction = offset / _radius()
		queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		dodge_pressed.emit()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		ability_pressed.emit()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		swap_pressed.emit()


func _attack_center() -> Vector2:
	return Vector2(42 if _left else size.x - 42, size.y - 40)


func _swap_center() -> Vector2:
	return Vector2(96 if _left else size.x - 96, size.y - 92)


func _ability_center() -> Vector2:
	return Vector2(40 if _left else size.x - 40, size.y - 102)


func _button_center() -> Vector2:
	return Vector2(104 if _left else size.x - 104, size.y - 32)


## A square pixel button as the HUD sheet of the design draws it.
func _key(center: Vector2, half: float, face: Color, dark: Color, light: Color) -> void:
	var box := Rect2(center - Vector2(half, half), Vector2(half, half) * 2)
	var line := Color("0b0816")
	draw_rect(box.grow_individual(2, 0, 2, 0), line)
	draw_rect(box.grow_individual(0, 2, 0, 2), line)
	draw_rect(box, face)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 2)), light)
	draw_rect(Rect2(box.position.x, box.end.y - 4, box.size.x, 4), dark)


## An icon of the design's small sheet.
func _icon(center: Vector2, index: int, tint := Color.WHITE, side := 24.0) -> void:
	draw_texture_rect_region(ICONS, Rect2(center - Vector2(side, side) / 2, Vector2(side, side)), Rect2(index % 10 * 24, index / 10 * 24, 24, 24), tint)


func _draw() -> void:
	var pressed := _fire_finger != -1
	_key(_attack_center(), 26, Color("c23a4c") if pressed else Color("ff5c6c", 0.9), Color("a8293f"), Color("ffa3ac"))
	_icon(_attack_center(), 0, Color.WHITE, 36.0)
	if _other:
		var face := Color("ffa62e", 0.9) if _taking else Color("34295f", 0.85)
		_key(_swap_center(), 17, face, Color("231b40"), Color("6d5fae"))
		var side: Vector2 = _other.get_size() * minf(30.0 / _other.get_width(), 30.0 / _other.get_height())
		draw_texture_rect(_other, Rect2(_swap_center() - side / 2, side), false)
	_key(_button_center(), 18, Color("4b3f82", 0.85), Color("34295f"), Color("6d5fae"))
	_icon(_button_center(), 9)
	var ready := _wait <= 0 and _affordable
	if ready:
		_key(_ability_center(), 18, Color("ff4fc0", 0.9), Color("c4208f"), Color("ffb8ec"))
	else:
		_key(_ability_center(), 18, Color("34295f", 0.85), Color("231b40"), Color("4b3f82"))
	_icon(_ability_center(), 19, Color.WHITE if ready else Color(1, 1, 1, 0.45))
	if _wait > 0:
		draw_string(FONT, _ability_center() + Vector2(-24, -26), str(ceili(_wait)), HORIZONTAL_ALIGNMENT_CENTER, 48, 12)
	var floating: bool = Meta.setting("float_stick")
	var reach := _radius()
	if _finger != -1 or not floating:
		var at := _origin if _finger != -1 else _home()
		var knob := _knob if _finger != -1 else at
		_key(at, reach * 0.75, Color("171229", 0.45), Color("0b0816", 0.5), Color("34295f", 0.6))
		_key(knob, reach * 0.34, Color("6d5fae", 0.85), Color("4b3f82"), Color("9a8cd6"))
