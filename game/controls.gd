extends Control
## Touch controls: a floating stick on the left half; attack, ability and dodge buttons
## bottom right. Desktop: WASD or arrows to move, J to attack, Space to dodge, E for the
## ability, Q to change the weapon. Near something usable J and the attack button use it.

signal dodge_pressed
signal ability_pressed
## Changes to the other weapon.
signal swap_pressed
## The attack button while it stands for "open", "take" and the like.
signal action_pressed

const STICK_RADIUS := 34.0
const Meta := preload("res://game/meta.gd")
const ICONS := preload("res://assets/design/fd8bcbfd.png")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const BUTTON_RADIUS := 24.0
const ATTACK_RADIUS := 34.0
## A quick tap still counts if the weapon gets ready within this time.
const TAP_TIME := 0.2

var direction := Vector2.ZERO
## In the hall there is only the stick and the action button.
var hub := false
## Holds the attack down from code (tests).
var held := false
var _fire_finger := -1
var _tap_left := 0.0
var _weapon: Texture2D
var _cost := 0.0
var _melee := false
var _paid := true
var _action := ""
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
	if _action != "":
		return false
	return held or _fire_finger != -1 or _tap_left > 0 or Input.is_physical_key_pressed(KEY_J)


## The weapon in the hands, for the swap button and the look of the attack button.
func set_weapon(picture: Texture2D, cost: float, melee: bool, paid: bool) -> void:
	_weapon = picture
	_cost = cost
	_melee = melee
	_paid = paid
	queue_redraw()


## "" for attack; a word turns the attack button into the "!" button.
func set_action(word: String) -> void:
	if word != _action:
		_action = word
		_tap_left = 0.0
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
			if _action != "":
				action_pressed.emit()
			else:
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
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J and _action != "":
		action_pressed.emit()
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


## A crosshair for guns, one plain blade for melee weapons.
func _attack_icon(at: Vector2) -> void:
	var line := Color("0b0816")
	if _melee:
		var tip := at + Vector2(13, -13)
		var grip := at + Vector2(-12, 12)
		var across := Vector2(1, 1).normalized()
		var guard := at + Vector2(-5, 5)
		draw_line(grip, tip, line, 9)
		draw_line(guard - across * 10, guard + across * 10, line, 8)
		draw_line(grip, guard, Color("c8894a"), 5)
		draw_line(guard, tip - Vector2(2, -2), Color.WHITE, 5)
		draw_line(guard - across * 8, guard + across * 8, Color("ffe45e"), 4)
		return
	for pass_color: Array in [[line, 6.0], [Color.WHITE, 3.0]]:
		draw_arc(at, 11, 0, TAU, 24, pass_color[0], pass_color[1])
		for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(at + side * 7, at + side * 17, pass_color[0], pass_color[1])
	draw_circle(at, 3, Color.WHITE)


## Two arrowheads with streaks behind: a quick dash.
func _dash_icon(at: Vector2) -> void:
	for pass_color: Array in [[Color("0b0816"), 6.0], [Color.WHITE, 3.0]]:
		for x: float in [-1.0, 7.0]:
			draw_polyline(PackedVector2Array([at + Vector2(x, -8), at + Vector2(x + 7, 0), at + Vector2(x, 8)]), pass_color[0], pass_color[1])
		for y: float in [-5.0, 0.0, 5.0]:
			draw_line(at + Vector2(-12 if y == 0.0 else -10, y), at + Vector2(-4, y), pass_color[0], pass_color[1] - 1.0)


## A see-through key with a dashed rim: the weapon in the hands, tap to change.
func _weapon_key() -> void:
	var box := Rect2(_swap_center() - Vector2(19, 19), Vector2(38, 38))
	draw_rect(box, Color("171229", 0.35))
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], Color(1, 1, 1, 0.6), 1.5, 4.0)
	if _weapon:
		var side: Vector2 = _weapon.get_size() * minf(30.0 / _weapon.get_width(), 30.0 / _weapon.get_height())
		draw_texture_rect(_weapon, Rect2(_swap_center() - side / 2, side), false, Color(1, 1, 1, 0.8))
	var text := String.num(_cost, 1).trim_suffix(".0")
	var at := _swap_center() + Vector2(23 if _left else -55, 5)
	var align := HORIZONTAL_ALIGNMENT_LEFT if _left else HORIZONTAL_ALIGNMENT_RIGHT
	draw_string_outline(FONT, at, text, align, 32, 13, 4, Color("0b0816"))
	draw_string(FONT, at, text, align, 32, 13, Color("aef4ff") if _paid else Color("ff5c6c"))


func _draw() -> void:
	var pressed := _fire_finger != -1
	if hub:
		if _action != "":
			_action_key()
		_stick()
		return
	if _action != "":
		_action_key()
	else:
		_key(_attack_center(), 26, Color("c23a4c") if pressed else Color("ff5c6c", 0.9), Color("a8293f"), Color("ffa3ac"))
		_attack_icon(_attack_center())
	_weapon_key()
	_key(_button_center(), 18, Color("4b3f82", 0.85), Color("34295f"), Color("6d5fae"))
	_dash_icon(_button_center())
	var ready := _wait <= 0 and _affordable
	if ready:
		_key(_ability_center(), 18, Color("ff4fc0", 0.9), Color("c4208f"), Color("ffb8ec"))
	else:
		_key(_ability_center(), 18, Color("34295f", 0.85), Color("231b40"), Color("4b3f82"))
	_icon(_ability_center(), 19, Color.WHITE if ready else Color(1, 1, 1, 0.45))
	if _wait > 0:
		draw_string(FONT, _ability_center() + Vector2(-24, -26), str(ceili(_wait)), HORIZONTAL_ALIGNMENT_CENTER, 48, 12)
	_stick()


## The attack key turned gold with a "!": there is something to do here.
func _action_key() -> void:
	var at := _attack_center()
	_key(at, 26, Color("ffa62e"), Color("c4701f"), Color("ffe45e"))
	var from := at + Vector2(-26, 14)
	draw_string_outline(FONT, from, "!", HORIZONTAL_ALIGNMENT_CENTER, 52, 44, 8, Color("0b0816"))
	draw_string(FONT, from, "!", HORIZONTAL_ALIGNMENT_CENTER, 52, 44)


func _stick() -> void:
	var floating: bool = Meta.setting("float_stick")
	var reach := _radius()
	if _finger != -1 or not floating:
		var at := _origin if _finger != -1 else _home()
		var knob := _knob if _finger != -1 else at
		_key(at, reach * 0.75, Color("171229", 0.45), Color("0b0816", 0.5), Color("34295f", 0.6))
		_key(knob, reach * 0.34, Color("6d5fae", 0.85), Color("4b3f82"), Color("9a8cd6"))
