extends "res://game/hud.gd"
## The hall's HUD: the same chip and pills as in a run, with what lasts between runs.

signal menu_pressed

const Altar := preload("res://game/altar.gd")
const GEM := 30
const CUP := 54
const HOME := 33


func _ready() -> void:
	super()
	_pause.pressed.connect(func() -> void: menu_pressed.emit())


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var data: Dictionary = SaveGame.data
	var hero: String = data["hero"]
	# Level and how far the next one is: each level asks 250 more than the last.
	var left: int = data["xp"]
	var level: int = SaveGame.level_for(left)
	left -= 125 * level * (level - 1)
	_box(Rect2(8, 7, 146, 36))
	draw_rect(Rect2(12, 10, 30, 30), LINE)
	var face := "por-hero-" + hero
	_picture(face, Vector2(12, 10), 30.0 / SpriteLibrary.frame(face).get_width())
	_words(Vector2(48, 21), String(Data.heroes[hero]["name"]), 10)
	var rank := "LV %d" % level
	_words(Vector2(148 - _width(rank, 10), 21), rank, 10, GOLD)
	_bar(Vector2(47, 26), "ui-bar-xp", left / (250.0 * level), 1.5)
	# Purse and records.
	var best: int = data["best_floor"]
	var x := 10.0
	x = _pill(Vector2(x, 47), ESSENCE, str(data["essence"]), Color("d9b8ff"))
	x = _pill(Vector2(x, 47), GEM, str(Store.gems), Color("aef4ff"))
	x = _pill(Vector2(x, 47), FLAG, "%d-%d" % [best / 10, best % 10] if best > 0 else "-")
	_pill(Vector2(x, 47), CUP, str(data["wins"]))
	# Until the first rank is bought, the hall says where essence goes.
	var ranks: Array = Altar.NODES.keys().map(func(id: String) -> int: return Altar.rank(id))
	if ranks.max() == 0 and data["essence"] >= Altar.COSTS[0]:
		var line := "You can grow stronger: visit the Altar"
		var area := Rect2((size.x - _width(line, 10) - 18) / 2, size.y - 24, _width(line, 10) + 18, 17)
		_box(area, PANEL, GOLD)
		_words(area.position + Vector2(9, 12), line, 10, GOLD)
	# Menu, where a run keeps its pause.
	var menu := Rect2(_pause.position, _pause.size)
	_box(menu, Color("34295f"))
	_icon(menu.position + Vector2(5, 5), HOME, 16)
