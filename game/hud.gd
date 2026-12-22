extends Control
## The in-run HUD: the design's hero chip and pills with the pack's bars and banners.

signal pause_pressed

const Meta := preload("res://game/meta.gd")
const ICONS := preload("res://assets/design/fd8bcbfd.png")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const LINE := Color("0b0816")
const PANEL := Color("231b40")
const EDGE := Color("4b3f82")
const GOLD := Color("ffe45e")
## Cells of the design's small icon sheet.
const COIN := 29
const KEY := 26
const FLAG := 63

var run: Node
var _pause := Button.new()
var _toast := ""
var _toast_left := 0.0
var _banner := ""
var _banner_time := 0.0
var _combo_shown := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause.flat = true
	_pause.focus_mode = Control.FOCUS_NONE
	for style: String in ["normal", "hover", "pressed", "focus"]:
		_pause.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause.position = Vector2(-32, 6)
	_pause.size = Vector2(26, 26)
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause)


func toast(text: String) -> void:
	_toast = text
	_toast_left = 2.0


## One of the pack's banners: "ui-hud-clear" or "ui-hud-warning".
func banner(sprite: String) -> void:
	_banner = sprite
	_banner_time = 0.0


func _process(delta: float) -> void:
	_toast_left -= delta
	_banner_time += delta
	if _banner_time > 1.6:
		_banner = ""
	queue_redraw()


func _box(area: Rect2, face := PANEL, edge := EDGE) -> void:
	draw_rect(area.grow_individual(2, 0, 2, 0), LINE)
	draw_rect(area.grow_individual(0, 2, 0, 2), LINE)
	draw_rect(area, face)
	draw_rect(area.grow(-0.5), edge, false, 1)


func _words(at: Vector2, text: String, points: int, color := Color.WHITE) -> void:
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, LINE)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


func _width(text: String, points: int) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x


func _icon(at: Vector2, index: int, side := 12.0) -> void:
	draw_texture_rect_region(ICONS, Rect2(at, Vector2(side, side)), Rect2(index % 10 * 24, index / 10 * 24, 24, 24))


## A pill with an icon and a number; returns where the next one starts.
func _pill(at: Vector2, icon: int, text: String, color := Color.WHITE) -> float:
	var wide := 22 + _width(text, 10)
	_box(Rect2(at, Vector2(wide, 15)))
	_icon(at + Vector2(3, 1.5), icon)
	_words(at + Vector2(18, 11), text, 10, color)
	return at.x + wide + 7


## A bar of the pack: the full frame cut at the value, the rest taken from the empty one.
func _bar(at: Vector2, sprite: String, ratio: float, times := 2.0) -> void:
	var full := SpriteLibrary.frame(sprite, 0) as AtlasTexture
	var low := SpriteLibrary.frame(sprite, 2) as AtlasTexture
	var high := full.region.size.y
	var wide := full.region.size.x
	var cut := 2 + roundf((wide - 4) * clampf(ratio, 0, 1))
	var part := func(from: AtlasTexture, left: float, take: float, x: float, shown: float) -> void:
		draw_texture_rect_region(from.atlas, Rect2(at + Vector2(x, 0) * times, Vector2(shown, high) * times),
			Rect2(from.region.position + Vector2(left, 0), Vector2(take, high)))
	part.call(full, 0.0, cut, 0.0, cut)
	if cut < wide - 2:
		part.call(low, wide - 8, 1.0, cut, wide - 2 - cut)
	part.call(low, wide - 2, 2.0, wide - 2, 2.0)


func _picture(sprite: String, at: Vector2, times := 1.0, frame := 0) -> void:
	var texture := SpriteLibrary.frame(sprite, frame)
	draw_texture_rect(texture, Rect2(at, texture.get_size() * times), false)


func _draw() -> void:
	if not run:
		return
	var hero: Node = run.hero()
	if hero.hp < hero.max_hp * 0.3 and hero.hp > 0:
		var vignette := SpriteLibrary.frame("ui-hud-vignette", int(_banner_time * 6) % 4)
		draw_texture_rect(vignette, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.3))
	# Hero chip: portrait, health and energy.
	_box(Rect2(8, 7, 146, 36))
	draw_rect(Rect2(12, 10, 30, 30), LINE)
	_picture("por-hero-" + String(Meta.data()["hero"]), Vector2(12, 10), 30.0 / SpriteLibrary.frame("por-hero-" + String(Meta.data()["hero"])).get_width())
	_bar(Vector2(47, 10), "ui-bar-hp", hero.hp / hero.max_hp, 1.5)
	_bar(Vector2(47, 26), "ui-bar-mp", hero.energy / hero.max_energy, 1.5)
	_words(Vector2(128, 20), str(ceili(hero.hp)), 9)
	_words(Vector2(128, 36), str(int(hero.energy)), 9)
	if hero.hp < hero.max_hp * 0.3 and hero.hp > 0:
		_picture("fb-heartbeat", Vector2(158, 8), 1.0, int(_banner_time * 8) % 8)
	# Floor, coins and keys.
	var x := 10.0
	x = _pill(Vector2(x, 47), FLAG, "%d-%d" % [run.floor_number, run.stage])
	x = _pill(Vector2(x, 47), COIN, str(int(run.coins)), GOLD)
	if run.keys > 0:
		_pill(Vector2(x, 47), KEY, str(run.keys))
	# The two weapons; the one in the hands is framed in gold.
	for i in 2:
		var box := Rect2(10 + i * 33, 68, 28, 22)
		_box(box, PANEL, GOLD if i == hero.slot else EDGE)
		if hero.weapons[i] == "":
			continue
		var texture := SpriteLibrary.frame(hero.weapons[i])
		var side: Vector2 = texture.get_size() * minf(22.0 / texture.get_width(), 18.0 / texture.get_height())
		draw_texture_rect(texture, Rect2(box.get_center() - side / 2, side), false)
	var cost: float = hero.weapon["energy"] * hero.energy_scale
	if cost > 0:
		_words(Vector2(78, 83), "-%s" % String.num(cost, 1).trim_suffix(".0"), 9, Color("aef4ff") if hero.energy >= cost else Color("ff5c6c"))
	var near: Array = run.loot.near_arm()
	if not near.is_empty():
		var row: Dictionary = Data.weapon(near[1])
		var info := "%s · %s · %s energy" % [row["name"], String(row["rarity"]).capitalize(), String.num(hero.cost_of(near[1]), 1).trim_suffix(".0")]
		var wide := _width(info, 10) + 14
		_box(Rect2((size.x - wide) / 2, size.y - 62, wide, 16))
		_words(Vector2((size.x - wide) / 2 + 7, size.y - 50), info, 10, GOLD)
	# Pause.
	var pause := Rect2(_pause.position, _pause.size)
	_box(pause, Color("34295f"))
	_icon(pause.position + Vector2(5, 5), 39, 16)
	var boss: Node = run.boss()
	if boss:
		var title: String = boss.title
		_words(Vector2((size.x - _width(title, 10)) / 2, 15), title, 10, Color("ffb8ec"))
		_bar(Vector2((size.x - 144) / 2, 18), "ui-bar-boss2", maxf(boss.hp, 0) / boss.max_hp)
	if run.combo >= 3:
		var text := "x%d COMBO" % run.combo
		_words(Vector2(size.x - 58 - _width(text, 12), 22), text, 12, GOLD)
	if _banner != "":
		var index := mini(int(_banner_time * 10), 5) if _banner == "ui-hud-clear" else int(_banner_time * 6) % 4
		var texture := SpriteLibrary.frame(_banner, index)
		_picture(_banner, Vector2((size.x - texture.get_width() * 2) / 2, 96), 2.0, index)
	if _toast_left > 0:
		var fade := minf(1.0, _toast_left * 2.5)
		var wide := _width(_toast, 11) + 18
		var area := Rect2((size.x - wide) / 2, size.y - 40, wide, 18)
		draw_rect(area.grow(2), Color(LINE, fade))
		draw_rect(area, Color(PANEL, fade))
		draw_rect(Rect2(area.position, Vector2(3, area.size.y)), Color(GOLD, fade))
		draw_string(FONT, area.position + Vector2(10, 13), _toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, fade))
