extends CanvasLayer
## The story before the first walk into the hall, told by data/story.json.
## A tap turns the page, a tap on the left edge turns it back; SKIP leaves at once.

signal ended

const Page := preload("res://game/story_page.gd")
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
var _stage := Control.new()
var _now: Page
var _words := Label.new()
var _band := ColorRect.new()
var _chapter := Label.new()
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
	_text(_chapter, 10, Color("ffe45e"))
	_line.color = Color("ffe45e", 0.8)
	add_child(_line)
	for node: Control in [_stage, _white, _band, _words, _chapter, _line]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skip := Button.new()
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
	_show()


func _text(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)


## How long a page stays: as asked, but never less than its caption takes to read.
static func seconds(data: Dictionary) -> float:
	var words := String(data.get("say", ""))
	return maxf(float(data.get("seconds", 3.5)), LOOK + words.length() / LETTERS if words != "" else 0.0)


func _show() -> void:
	var data: Dictionary = PAGES[page]
	_left = seconds(data)
	_shown = 0.0
	_hit = false
	_shake = 0.0
	var old := _now
	# A page is a whole sheet of frames: only the one on show and the next are kept.
	SpriteLibrary.forget()
	_now = Page.new()
	_now.data = data
	_now.length = _left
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
	for back in range(page, -1, -1):
		if PAGES[back].has("chapter"):
			_chapter.text = PAGES[back]["chapter"]
			break
	if data.has("sound") and float(data.get("sound_at", 0.0)) <= 0.0:
		Sound.play(data["sound"])


func _process(delta: float) -> void:
	var before := _shown
	_shown += delta
	_left -= delta
	var data: Dictionary = PAGES[page]
	var at := float(data.get("sound_at", 0.0))
	if data.has("sound") and at > 0.0 and before < at and _shown >= at:
		Sound.play(data["sound"])
	# A hammer falls again and again.
	var again := float(data.get("sound_every", 0.0))
	if again > 0.0 and before > at and floorf((before - at) / again) < floorf((_shown - at) / again):
		Sound.play(data["sound"])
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
	_chapter.position = area.position + Vector2(10, 8)
	_line.position = Vector2(area.position.x, area.end.y - 2)
	_line.size = Vector2(area.size.x * (page + clampf(1.0 - _left / _now.length, 0.0, 1.0)) / PAGES.size(), 2)


func _on_input(event: InputEvent) -> void:
	# A moment on each page first, so that one long press does not fly through.
	if event is InputEventMouseButton and event.pressed and _shown > FADE:
		if event.position.x < get_viewport().get_visible_rect().size.x * BACK and page > 0:
			page -= 1
			_show()
		else:
			turn()


func turn() -> void:
	if page + 1 >= PAGES.size():
		finish()
		return
	page += 1
	_show()


func finish() -> void:
	if _over:
		return
	_over = true
	ended.emit()
	queue_free()
