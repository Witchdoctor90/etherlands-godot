extends Node2D
## The hall between runs: heroes to pick, things to use and the portal to the dungeon.
## No people but the heroes: the strange ones of the dungeon stay a rare sight.
## Walk up to something and press the button.

signal chosen(action: String)

const Room := preload("res://game/room.gd")
const Hero := preload("res://game/hero.gd")
const Controls := preload("res://game/controls.gd")
const Meta := preload("res://game/meta.gd")
const Difficulty := preload("res://game/difficulty.gd")
## Far enough out that the whole hall is in sight.
const ZOOM := 1.2
const REACH := 30.0

var _room: Node2D
var _world := Node2D.new()
var _hero: CharacterBody2D
var _camera := Camera2D.new()
var _layer := CanvasLayer.new()
var _controls := Controls.new()
## Things to walk up to: {at, word, action}.
var _stations: Array = []
var _focus: Dictionary = {}


func _ready() -> void:
	var biome: Dictionary = Data.biomes.values().filter(func(row: Dictionary) -> bool: return row["id"] == "dungeon")[0]
	_room = Room.new()
	# A dry hall: no pools between the stations.
	var dry := biome.duplicate()
	dry["liquid"] = ""
	_room.setup([], 7, dry)
	add_child(_room)
	_world.y_sort_enabled = true
	add_child(_world)
	# Only banners by the portal: stray furniture would look like something to use.
	for side in [-1, 1]:
		_picture("pr-banner-2", Vector2(Room.SIZE.x / 2 + side * 56, 126))
	_build()
	_hero = Hero.new()
	_hero.setup(SaveGame.data["hero"])
	_hero.position = Room.SIZE / 2 + Vector2(0, 80)
	_world.add_child(_hero)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_hero.add_child(_camera)
	_camera.make_current()
	add_child(_layer)
	_controls.hub = true
	_controls.action_pressed.connect(use)
	_layer.add_child(_controls)
	_top_bar()
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _build() -> void:
	var middle := Room.SIZE.x / 2
	var level := Difficulty.selected()
	_station("portal", Vector2(middle, 130), "ENTER THE DUNGEON", "PLAY", "Loadout", "Difficulty %d" % level if level > 0 else "")
	# The other heroes wait on both sides of the hall.
	var others: Array = Data.heroes.keys().filter(func(id: String) -> bool: return id != SaveGame.data["hero"])
	for i in others.size():
		var id: String = others[i]
		var at := Vector2(56 + i * 52, 132) if i < 3 else Vector2(Room.SIZE.x - 56 - (i - 3) * 52, 132)
		var open := Meta.unlocked(id)
		var node := _station("hero-%s-idle" % id, at, String(Data.heroes[id]["name"]).to_upper(), "PICK" if open else "UNLOCK",
			"@hero:" + id if open else "HeroLocked", "")
		if not open:
			node.modulate = Color(0.25, 0.22, 0.4)
	var plans := Meta.section("blueprints").size()
	_station("pr-anvil", Vector2(72, 196), "FORGE", "FORGE", "Forge", "%d plans" % plans)
	_station("it-chest-magic", Vector2(148, 250), "SHOP", "TRADE", "GemStore", "")
	_station("uni-prop-sack", Vector2(Room.SIZE.x - 148, 250), "DAILY DEAL", "LOOK", "DailyDeal", "")
	var quests := Meta.todays_quests().filter(func(id: String) -> bool: return Meta.quest_claimable(id)).size() + int(Meta.login_ready())
	_station("pr-sign", Vector2(Room.SIZE.x - 72, 196), "QUESTS", "ASK", "DailyQuests", "%d ready" % quests if quests > 0 else "")
	_station("pr-bookshelf", Vector2(middle - 76, 184), "TALENTS", "LEARN", "Talents", "")
	var total := Meta.achievements.size()
	var done := Meta.achievements.keys().filter(func(id: String) -> bool: return Meta.done(id)).size()
	_station("ic2-trophy", Vector2(middle + 76, 184), "TROPHIES", "SEE", "Achievements", "%d / %d" % [done, total])


## A thing with its name over it; "note" is the progress shown under the name.
func _station(sprite: String, at: Vector2, title: String, word: String, action: String, note: String) -> AnimatedSprite2D:
	var node := _picture(sprite, at)
	# Things are drawn small; doubled, they stand as tall as the heroes beside them.
	var grown := 1.0 if sprite.begins_with("hero-") or sprite.begins_with("room-portal") else 2.0
	node.scale = Vector2.ONE * grown
	# The name over it, the progress under its feet.
	_caption(title, at + Vector2(0, -SpriteLibrary.frame(sprite).get_height() * grown - 13), Color("ffe45e"))
	if note != "":
		_caption(note, at + Vector2(0, 2), Color("aef4ff"))
	_stations.append({"at": at, "word": word, "action": action})
	return node


## One centred line in the hall; "at" is the middle of its top edge.
func _caption(text: String, at: Vector2, color: Color) -> void:
	var words := Label.new()
	words.text = text
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.size = Vector2(120, 12)
	words.position = at + Vector2(-60, 0)
	words.add_theme_font_size_override("font_size", 8)
	words.add_theme_constant_override("outline_size", 3)
	words.add_theme_color_override("font_outline_color", Color("0b0816"))
	words.add_theme_color_override("font_color", color)
	words.z_index = 5
	add_child(words)


## A sprite whose feet are at the point.
func _picture(sprite: String, at: Vector2) -> AnimatedSprite2D:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": sprite}, [])
	node.offset = Vector2(0, -SpriteLibrary.frame(sprite).get_height() / 2.0)
	node.position = at
	_world.add_child(node)
	node.play(&"idle")
	return node


func _top_bar() -> void:
	var back := Button.new()
	back.text = "MENU"
	back.position = Vector2(8, 8)
	back.add_theme_font_size_override("font_size", 10)
	back.pressed.connect(func() -> void: chosen.emit("@menu"))
	_layer.add_child(back)
	var words := Label.new()
	var best: int = SaveGame.data["best_floor"]
	words.text = "LV %d    Coins %d    Gems %d    Best %s    Wins %d" % [SaveGame.level_for(SaveGame.data["xp"]),
		SaveGame.data["coins"], Store.gems, "%d-%d" % [best / 10, best % 10] if best > 0 else "-", SaveGame.data["wins"]]
	words.position = Vector2(62, 11)
	words.add_theme_font_size_override("font_size", 10)
	words.add_theme_constant_override("outline_size", 3)
	words.add_theme_color_override("font_outline_color", Color("0b0816"))
	_layer.add_child(words)


func _physics_process(delta: float) -> void:
	_hero.step(delta, _controls.move_vector(), [])
	_focus = {}
	var best := REACH
	for station: Dictionary in _stations:
		var distance: float = _hero.position.distance_to(station["at"])
		if distance < best:
			best = distance
			_focus = station
	_controls.set_action(_focus.get("word", ""))


## The action button: opens what the hero stands at.
func use() -> void:
	if not _focus.is_empty():
		chosen.emit(_focus["action"])


## Hidden and still while a screen is on top.
func set_active(active: bool) -> void:
	_controls.release()
	_layer.visible = active
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if active:
		_camera.make_current()


func _fit_camera() -> void:
	var view := get_viewport_rect().size / ZOOM
	var spare := Vector2(maxf(view.x - Room.SIZE.x, 0), maxf(view.y - Room.SIZE.y, 0)) / 2
	_camera.limit_left = int(-spare.x)
	_camera.limit_top = int(-spare.y)
	_camera.limit_right = int(Room.SIZE.x + spare.x)
	_camera.limit_bottom = int(Room.SIZE.y + spare.y)
