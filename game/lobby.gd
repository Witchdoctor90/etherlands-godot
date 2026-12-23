extends Node2D
## The hall between runs: heroes to pick, things to use and the portal to the dungeon.
## No people but the heroes: the strange ones of the dungeon stay a rare sight.
## Walk up to something and press the button.

signal chosen(action: String)

const Hud := preload("res://game/lobby_hud.gd")
const RunSave := preload("res://game/run_save.gd")
const Room := preload("res://game/room.gd")
const Hero := preload("res://game/hero.gd")
const Controls := preload("res://game/controls.gd")
const Lights := preload("res://game/lights.gd")
const Meta := preload("res://game/meta.gd")
const Skins := preload("res://game/skins.gd")
const Difficulty := preload("res://game/difficulty.gd")
## Far enough out that the whole hall is in sight.
const ZOOM := 1.2
const REACH := 30.0
## The doorway to the training room: walking through it is all it takes.
const TRAINING_DOOR := Vector2i.RIGHT
const ScreenFx := preload("res://game/screen_fx.gd")

## True when the hero comes back from the training room, so it stands by that door.
var from_training := false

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
	_room.setup([TRAINING_DOOR], 7, dry)
	add_child(_room)
	var lights := Lights.new()
	lights.begin("dungeon")
	for at: Vector2 in _room.torches:
		lights.lamp(at + Vector2(0, 10), 46.0, lights.flame(), 0.34)
	# The portal, the altar and the two banners.
	lights.lamp(Vector2(Room.SIZE.x / 2, 148), 80.0, Color("7fe9ff"), 0.36)
	lights.lamp(Vector2(Room.SIZE.x / 2, 258), 52.0, Color("ffd27a"), 0.3)
	for side in [-1, 1]:
		lights.lamp(Vector2(Room.SIZE.x / 2 + side * 56, 146), 40.0, lights.flame(), 0.3)
	add_child(lights)
	_world.y_sort_enabled = true
	add_child(_world)
	# Only banners by the portal: stray furniture would look like something to use.
	for side in [-1, 1]:
		_picture("pr-banner-2", Vector2(Room.SIZE.x / 2 + side * 56, 152))
	_build()
	_hero = Hero.new()
	_hero.setup(SaveGame.data["hero"])
	_hero.position = Room.SIZE / 2 + Vector2(0, 62)
	if from_training:
		_hero.position = Room.entrance(TRAINING_DOOR)
	_caption("TRAINING", Room.entrance(TRAINING_DOOR) + Vector2(-4, -44), Color("ffe45e"))
	_world.add_child(_hero)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_hero.add_child(_camera)
	_camera.make_current()
	add_child(_layer)
	_controls.hub = true
	_controls.action_pressed.connect(use)
	_layer.add_child(_controls)
	_top_bar()
	if from_training:
		var fx := ScreenFx.new()
		_layer.add_child(fx)
		fx.wipe("fx-tr-iris", false, 0.3)
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _build() -> void:
	var middle := Room.SIZE.x / 2
	var level := Difficulty.selected()
	var saved := RunSave.read()
	if saved.is_empty() or saved.has("result"):
		_station("portal", Vector2(middle, 156), "ENTER THE DUNGEON", "PLAY", "Loadout", "Difficulty %d" % level if level > 0 else "")
	else:
		_station("portal", Vector2(middle, 156), "CONTINUE THE RUN", "PLAY", "@continue",
			"%s  %d-%d" % [Data.heroes[saved["hero_id"]]["name"], saved["floor_number"], saved["stage"]])
		_station("uni-prop-shard", Vector2(middle + 78, 168), "GIVE IT UP", "END", "@abandon", "")
	# The other heroes wait on both sides of the hall.
	var others: Array = Data.heroes.keys().filter(func(id: String) -> bool: return id != SaveGame.data["hero"])
	for i in others.size():
		var id: String = others[i]
		var at := Vector2(56 + i * 52, 160) if i < 3 else Vector2(Room.SIZE.x - 76 - (i - 3) * 52, 160)
		var open := Meta.unlocked(id)
		var node := _station("hero-%s-idle" % id, at, String(Data.heroes[id]["name"]).to_upper(), "PICK" if open else "UNLOCK",
			"@hero:" + id if open else "@locked:" + id, "")
		if not open:
			node.modulate = Color(0.25, 0.22, 0.4)
	_station("pr-altar-1", Vector2(middle, 266), "ALTAR", "PRAY", "Altar", "")
	var plans := Meta.section("blueprints").size()
	_station("pr-anvil", Vector2(72, 220), "FORGE", "FORGE", "Forge", "%d plans" % plans)
	_station("it-chest-magic", Vector2(148, 270), "SHOP", "TRADE", "GemStore", "")
	_station("uni-prop-sack", Vector2(Room.SIZE.x - 148, 270), "DAILY DEAL", "LOOK", "DailyDeal", "")
	var quests := Meta.todays_quests().filter(func(id: String) -> bool: return Meta.quest_claimable(id)).size() + int(Meta.login_ready())
	_station("pr-statue-angel", Vector2(middle - 110, 140), "TUTORIAL", "LEARN", "@tutorial", "")
	_station("pr-sign", Vector2(Room.SIZE.x - 72, 220), "QUESTS", "ASK", "DailyQuests", "%d ready" % quests if quests > 0 else "")
	_station("uni-prop-armor", Vector2(108, 272), "WARDROBE", "DRESS", "Wardrobe",
		"%d / %d colours" % [Skins.count(), Skins.ALL.size()])
	_station("uni-wall-painting", Vector2(Room.SIZE.x - 108, 272), "RECORDS", "READ", "Leaderboard", "")
	_station("pr-bookshelf", Vector2(middle - 76, 208), "TALENTS", "LEARN", "Talents", "")
	var total := Meta.achievements.size()
	var done := Meta.achievements.keys().filter(func(id: String) -> bool: return Meta.done(id)).size()
	_station("ic2-trophy", Vector2(middle + 76, 208), "TROPHIES", "SEE", "Achievements", "%d / %d" % [done, total])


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
func _caption(text: String, at: Vector2, color: Color) -> Label:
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
	return words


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
	var hud := Hud.new()
	hud.menu_pressed.connect(func() -> void: chosen.emit("@menu"))
	_layer.add_child(hud)


func _physics_process(delta: float) -> void:
	_hero.step(delta, _controls.move_vector(), [])
	var past := (_hero.position - Room.entrance(TRAINING_DOOR)).dot(Vector2(TRAINING_DOOR))
	if past > 13 and absf(_hero.position.y - Room.SIZE.y / 2) < 18:
		chosen.emit("@train")
		return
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


var _said: Label


## Puts on what the wardrobe chose and says its name over the hero.
func dressed() -> void:
	var hero: String = SaveGame.data["hero"]
	_hero.wear_dye(Skins.dye(hero))
	var text := Skins.title(hero)
	if Skins.count() == 0:
		var row: Dictionary = Meta.achievements[Skins.ALL[Skins.closest()][2]]
		text = "No colours yet: %s" % String(row["text"]).to_lower()
	if is_instance_valid(_said):
		_said.queue_free()
	_said = _caption(text, _hero.position + Vector2(0, -40), Color("ffe45e"))
	get_tree().create_timer(2.0).timeout.connect(_said.queue_free)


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
