extends Control
## Touch controls: a floating stick on the left half, a dodge button bottom right.
## Desktop: WASD or arrows to move, Space to dodge, E for the ability.

signal dodge_pressed
signal ability_pressed

const STICK_RADIUS := 34.0
const BUTTON_RADIUS := 24.0

var direction := Vector2.ZERO
var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _ability := ""
var _wait := 0.0
var _affordable := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func move_vector() -> Vector2:
	var keys := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	keys += Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return keys.limit_length() if keys != Vector2.ZERO else direction


func set_ability(title: String, wait: float, affordable: bool) -> void:
	_ability = title
	_wait = wait
	_affordable = affordable
	queue_redraw()


func release() -> void:
	_finger = -1
	direction = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.distance_to(_button_center()) <= BUTTON_RADIUS * 1.4:
			dodge_pressed.emit()
		elif event.pressed and event.position.distance_to(_ability_center()) <= BUTTON_RADIUS * 1.2:
			ability_pressed.emit()
		elif event.pressed and _finger == -1 and event.position.x < size.x * 0.5:
			_finger = event.index
			_origin = event.position
			_knob = _origin
			queue_redraw()
		elif not event.pressed and event.index == _finger:
			release()
	elif event is InputEventScreenDrag and event.index == _finger:
		var offset: Vector2 = (event.position - _origin).limit_length(STICK_RADIUS)
		_knob = _origin + offset
		direction = offset / STICK_RADIUS
		queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		dodge_pressed.emit()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		ability_pressed.emit()


func _ability_center() -> Vector2:
	return size - Vector2(102, 32)


func _button_center() -> Vector2:
	return size - Vector2(44, 40)


func _draw() -> void:
	draw_circle(_button_center(), BUTTON_RADIUS, Color(0.3, 0.9, 0.9, 0.25))
	draw_arc(_button_center(), BUTTON_RADIUS, 0, TAU, 32, Color(0.3, 0.9, 0.9, 0.8), 2)
	draw_string(ThemeDB.fallback_font, _button_center() + Vector2(-18, 4), "DODGE", HORIZONTAL_ALIGNMENT_CENTER, 36, 9)
	var ready := _wait <= 0 and _affordable
	var color := Color(1.0, 0.75, 0.3) if ready else Color(0.6, 0.6, 0.6)
	draw_circle(_ability_center(), BUTTON_RADIUS, Color(color, 0.3 if ready else 0.15))
	draw_arc(_ability_center(), BUTTON_RADIUS, 0, TAU, 32, Color(color, 0.85), 2)
	var words := _ability.to_upper().split(" ")
	for i in words.size():
		draw_string(ThemeDB.fallback_font, _ability_center() + Vector2(-24, 3 + 9 * i - 4 * (words.size() - 1)), words[i], HORIZONTAL_ALIGNMENT_CENTER, 48, 8)
	if _wait > 0:
		draw_string(ThemeDB.fallback_font, _ability_center() + Vector2(-24, -BUTTON_RADIUS - 3), str(ceili(_wait)), HORIZONTAL_ALIGNMENT_CENTER, 48, 9)
	if _finger != -1:
		draw_arc(_origin, STICK_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.35), 2)
		draw_circle(_knob, 13, Color(1, 1, 1, 0.45))
