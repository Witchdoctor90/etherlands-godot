extends CanvasLayer
## The story before the first walk into the hall: six pictures and not one word.
## A tap turns the page; SKIP leaves at once.

signal ended

const PAGES: Array[String] = ["intro-0-world", "intro-1-guardians", "intro-1b-gaze", "intro-2-reach", "intro-2b-absorb",
	"intro-3-burst", "intro-3b-sunder", "intro-3c-ruin", "intro-3d-claim", "intro-3e-refuse", "intro-3f-turn", "intro-4-shards",
	"intro-4b-mother", "intro-5-forge", "intro-5b-throne", "intro-5c-fallen", "intro-5d-rise", "intro-6-gate"]
## Pages that play through once and hold their last frame.
const ONCE: Array[String] = ["intro-3f-turn"]
const PAGE_TIME := 3.5
const FADE := 0.35

var page := 0
var _left := PAGE_TIME
var _over := false
var _picture := TextureRect.new()


func _ready() -> void:
	layer = 30
	var black := ColorRect.new()
	black.color = Color("0b0816")
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.gui_input.connect(_on_input)
	add_child(black)
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	var skip := Button.new()
	skip.text = "SKIP"
	skip.flat = true
	skip.add_theme_font_size_override("font_size", 10)
	skip.add_theme_color_override("font_outline_color", Color("0b0816"))
	skip.add_theme_constant_override("outline_size", 4)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(-56, 6)
	skip.size = Vector2(48, 24)
	skip.pressed.connect(finish)
	add_child(skip)
	_show()


func _show() -> void:
	_left = PAGE_TIME
	# A page is a whole screen of frames: only the one on show and the next are kept.
	SpriteLibrary.forget()
	if page + 1 < PAGES.size():
		SpriteLibrary.warm([PAGES[page + 1]])
	_picture.texture = SpriteLibrary.frame(PAGES[page])
	_picture.modulate.a = 0.0
	create_tween().tween_property(_picture, "modulate:a", 1.0, FADE)


func _process(delta: float) -> void:
	var data := SpriteLibrary.entry(PAGES[page])
	var step := int((PAGE_TIME - _left) * float(data["fps"]))
	var frame := mini(step, int(data["frames"]) - 1) if PAGES[page] in ONCE else step % int(data["frames"])
	_picture.texture = SpriteLibrary.frame(PAGES[page], frame)
	_left -= delta
	if _left <= 0:
		turn()


func _on_input(event: InputEvent) -> void:
	# A moment on each page first, so that one long press does not fly through.
	if event is InputEventMouseButton and event.pressed and PAGE_TIME - _left > FADE:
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
