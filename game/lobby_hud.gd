extends "res://game/hud.gd"
## The hall's HUD: the same chip and pills as in a run, with what lasts between runs.

signal menu_pressed
## The last line has been said.
signal said

const GEM := 30
const CUP := 54
const HOME := 33


func _ready() -> void:
	super()
	_pause.pressed.connect(func() -> void: menu_pressed.emit())


func _process(delta: float) -> void:
	if talking() and _tell(delta):
		_turn()
	queue_redraw()


func _turn() -> void:
	next_line()
	if not talking():
		said.emit()


## A tap shows the whole line, and another turns it, once there has been time to see it.
func _input(event: InputEvent) -> void:
	if not (talking() and event is InputEventScreenTouch and event.pressed):
		return
	if finish():
		get_viewport().set_input_as_handled()
	elif _reading() - _talk_left > 0.7:
		get_viewport().set_input_as_handled()
		_turn()


func _draw() -> void:
	var data: Dictionary = SaveGame.data
	var hero: String = data["hero"]
	# Level and how far the next one is: each level asks 250 more than the last.
	var left: int = data["xp"]
	var level: int = SaveGame.level_for(left)
	left -= 125 * level * (level - 1)
	_box(Rect2(8, 7, 146, 36))
	draw_rect(Rect2(12, 10, 30, 30), LINE)
	var face: String = Skins.face(hero)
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
	# Menu, where a run keeps its pause.
	var menu := Rect2(_pause.position, _pause.size)
	_box(menu, Color("34295f"))
	_icon(menu.position + Vector2(5, 5), HOME, 16)
	if talking():
		_draw_words(Rect2((size.x - 300.0) / 2.0, size.y - 62.0, 300.0, 46.0))
