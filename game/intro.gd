extends CanvasLayer
## The story before the first walk into the hall, told by data/story.json.
## A tap turns the page, a tap on the left edge turns it back; SKIP leaves at once.

signal ended

const Page := preload("res://game/story_page.gd")
const Voices := preload("res://game/story_sound.gd")
const STORY := "res://data/story.json"
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const INK := Color("0b0816")
const FADE := 0.35
## Nobody is hurried: a caption stays long enough to be read, whatever the page asks for.
const LOOK := 1.8
const LETTERS := 15.0
## The part of the screen on the left that goes back.
const BACK := 0.2

static var PAGES: Array = JSON.parse_string(FileAccess.get_file_as_string(STORY))["pages"]

var page := 0
var _left := 0.0
var _shown := 0.0
var _over := false
## The way into the game: the last picture is entered through its gate, the dark closes and opens
## again round the hero. A skipped story only closes.
const DIVE := 1.15
const CLOSE := 0.45
const OPEN := 0.65
## Asked for the spot on the screen that the dark opens from; the middle without it.
var focus := Callable()
var _iris := ColorRect.new()
var _skip: Button
## The last picture was turned, not skipped.
var _entered := false
var _stage := Control.new()
var _now: Page
var _sound := Voices.new()
var _leapt := false
var _words := Label.new()
var _band := ColorRect.new()
var _line := ColorRect.new()
var _white := ColorRect.new()
var _shake := 0.0
var _hit := false


func _ready() -> void:
	layer = 30
	var black := ColorRect.new()
	black.color = INK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.gui_input.connect(_on_input)
	add_child(black)
	_stage.clip_contents = true
	add_child(_stage)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.color = Color(1, 1, 1, 0)
	add_child(_white)
	_band.color = Color(INK, 0.78)
	add_child(_band)
	_text(_words, 13, Color("f4ecd2"))
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.color = Color("ffe45e", 0.8)
	add_child(_line)
	for node: Control in [_stage, _white, _band, _words, _line]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skip := Button.new()
	_skip = skip
	skip.text = "SKIP"
	skip.flat = true
	skip.add_theme_font_size_override("font_size", 10)
	skip.add_theme_color_override("font_outline_color", INK)
	skip.add_theme_constant_override("outline_size", 4)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(-56, 6)
	skip.size = Vector2(48, 24)
	skip.pressed.connect(finish)
	add_child(skip)
	Sound.add_child(_sound)
	_show()


func _text(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)


## How long a page stays: as asked, but never less than its caption takes to read or to be told.
static func seconds(data: Dictionary) -> float:
	if data.has("voice"):
		return data["seconds"]
	var words := String(data.get("say", ""))
	return maxf(float(data.get("seconds", 3.5)), LOOK + words.length() / LETTERS if words != "" else 0.0)


func _show() -> void:
	var data: Dictionary = PAGES[page]
	# A page that ended between two frames owes the rest to the next, or the music would run ahead.
	_left = seconds(data) + maxf(minf(_left, 0.0), -0.2)
	_shown = 0.0
	_hit = false
	_shake = 0.0
	var old := _now
	# A page is a whole sheet of frames: only the one on show and the next are kept.
	SpriteLibrary.forget()
	_now = Page.new()
	_now.data = data
	_now.length = seconds(data)
	_stage.add_child(_now)
	if page + 1 < PAGES.size():
		SpriteLibrary.warm(Page.sprites(PAGES[page + 1]))
	_now.modulate.a = 0.0
	var melt := create_tween()
	melt.tween_property(_now, "modulate:a", 1.0, FADE)
	if old:
		melt.tween_callback(old.queue_free)
	_words.text = data.get("say", "")
	_words.modulate.a = 0.0
	_band.visible = _words.text != ""
	create_tween().tween_property(_words, "modulate:a", 1.0, FADE).set_delay(0.15)
	_sound.page(data, _leapt)
	_leapt = false


func _process(delta: float) -> void:
	if _over:
		if _now:
			_shown += delta
			_lay_out()
		return
	_shown += delta
	_left -= delta
	var data: Dictionary = PAGES[page]
	if not _hit and _shown >= float(data.get("hit", 0.0)):
		_hit = true
		_shake = float(data.get("shake", 0.0))
		_white.color.a = float(data.get("flash", 0.0))
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	_white.color.a = move_toward(_white.color.a, 0.0, delta * 1.8)
	_lay_out()
	if _left <= 0:
		turn()


## Everything keeps to the picture, whatever the shape of the screen.
func _lay_out() -> void:
	var screen := _stage.get_viewport_rect().size
	var fit := minf(screen.x / Page.SIZE.x, screen.y / Page.SIZE.y)
	var area := Rect2((screen - Page.SIZE * fit) / 2.0, Page.SIZE * fit)
	var push := Vector2(sin(_shown * 71.0), cos(_shown * 53.0)) * _shake * _shake * 9.0
	_stage.position = area.position
	_stage.size = area.size
	for node in _stage.get_children():
		node.place(area.size, push, _shown if node == _now else -1.0)
	var tall := 40.0 if _words.get_line_count() > 1 else 26.0
	_band.position = Vector2(area.position.x, area.end.y - tall)
	_band.size = Vector2(area.size.x, tall)
	_words.position = _band.position + Vector2(6, 0)
	_words.size = _band.size - Vector2(12, 2)
	_line.position = Vector2(area.position.x, area.end.y - 2)
	_line.size = Vector2(area.size.x * (page + clampf(1.0 - _left / _now.length, 0.0, 1.0)) / PAGES.size(), 2)


func _on_input(event: InputEvent) -> void:
	# A moment on each page first, so that one long press does not fly through.
	if not _over and event is InputEventMouseButton and event.pressed and _shown > FADE:
		_leapt = true
		if event.position.x < get_viewport().get_visible_rect().size.x * BACK and page > 0:
			page -= 1
			_show()
		else:
			turn()


func turn() -> void:
	if page + 1 >= PAGES.size():
		_entered = true
		finish()
		return
	page += 1
	_show()


## The end or a skip.
func finish() -> void:
	if _over:
		return
	_over = true
	var dives: bool = _entered
	_sound.close(dives)
	var screen := _stage.get_viewport_rect().size
	_iris.material = ShaderMaterial.new()
	_iris.material.shader = preload("res://game/story_iris.gdshader")
	_iris.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_iris)
	_iris.material.set_shader_parameter("area", screen)
	var way := create_tween()
	if dives:
		Sound.play("portal")
		way.tween_property(_now, "dive", 1.0, DIVE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		for node: Control in [_words, _band, _line, _skip]:
			way.parallel().tween_property(node, "modulate:a", 0.0, 0.2)
		way.parallel().tween_method(_window.bind(screen / 2), _far(screen / 2), 0.0, CLOSE).set_delay(DIVE - CLOSE)
	else:
		way.tween_method(_window.bind(screen / 2), _far(screen / 2), 0.0, CLOSE * 0.6)
	_window(_far(screen / 2), screen / 2)
	way.tween_callback(_hand_over)


func _exit_tree() -> void:
	# Taken away in the middle: nothing may go on talking.
	if is_instance_valid(_sound):
		_sound.close(false)


## Behind the dark the story makes room for the game, which goes on while the dark opens.
func _hand_over() -> void:
	for node in get_children():
		if node != _iris:
			node.queue_free()
	_now = null
	SpriteLibrary.forget()
	_iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ended.emit()
	var middle: Vector2 = focus.call() if focus.is_valid() else _iris.get_viewport_rect().size / 2
	var way := create_tween()
	way.tween_method(_window.bind(middle), 0.0, _far(middle), OPEN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	way.tween_callback(queue_free)


func _window(radius: float, middle: Vector2) -> void:
	_iris.material.set_shader_parameter("radius", radius)
	_iris.material.set_shader_parameter("middle", middle)


## A window so wide that nothing of the dark is left on the screen.
func _far(middle: Vector2) -> float:
	var screen := _stage.get_viewport_rect().size if is_instance_valid(_stage) else _iris.size
	return middle.max(screen - middle).length() + 26.0
