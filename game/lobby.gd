extends Node2D
## The hall between runs, and the two rooms off it: the heroes' and the arena's.
## No people but the heroes: the strange ones of the dungeon stay a rare sight.
## Walk up to something and press the button; walk through a door to change rooms.

signal chosen(action: String)

const Finale := preload("res://game/finale.gd")
const Endless := preload("res://game/endless.gd")
const Hud := preload("res://game/lobby_hud.gd")
const RunSave := preload("res://game/run_save.gd")
const Room := preload("res://game/room.gd")
const Hero := preload("res://game/hero.gd")
const Controls := preload("res://game/controls.gd")
const Lights := preload("res://game/lights.gd")
const Meta := preload("res://game/meta.gd")
const Skins := preload("res://game/skins.gd")
const Difficulty := preload("res://game/difficulty.gd")
const Altar := preload("res://game/altar.gd")
const Talents := preload("res://game/talents.gd")
const Forge := preload("res://game/forge.gd")
## Far enough out that the whole hall is in sight.
const ZOOM := 0.9375
const REACH := 30.0
## The doorways: walking through one is all it takes.
const TRAINING_DOOR := Vector2i.RIGHT
const HEROES_DOOR := Vector2i.LEFT
const ARENA_DOOR := Vector2i.UP
const DOORS := {
	"hall": {TRAINING_DOOR: "@train", HEROES_DOOR: "@room:heroes", ARENA_DOOR: "@room:arena"},
	"heroes": {Vector2i.RIGHT: "@room:hall"},
	"arena": {Vector2i.DOWN: "@room:hall"},
}
const DOOR_NAMES := {"@train": "TRAINING", "@room:heroes": "HEROES", "@room:arena": "ARENA", "@room:hall": "HALL"}
## Runs behind the player before a thing of the hall turns up; the rest are there from the start.
const APPEARS := {"Altar": 1, "DailyQuests": 1, "GemStore": 1, "Forge": 2, "Talents": 2, "Wardrobe": 2,
	"DailyDeal": 3, "Leaderboard": 3, "Achievements": 3, "@room:arena": 3}
const ScreenFx := preload("res://game/screen_fx.gd")

## Which of the three rooms this is.
var place := "hall"
## Where the hero stands on arrival; zero for the room's own spot.
var spot := Vector2.ZERO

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
	# Bare walls and floor: stray furniture would look like something to use.
	dry["props"] = ""
	dry["unique"] = ""
	if place == "arena":
		dry["floor"] = "arena-floor-1"
		dry["variants"] = "arena-floor-2|arena-floor-4"
		dry["accent"] = ""
		dry["decals"] = ""
	_room.setup(DOORS[place].keys().filter(func(door: Vector2i) -> bool: return _there(DOORS[place][door])), 7, dry)
	add_child(_room)
	var lights := Lights.new()
	lights.begin("dungeon")
	for at: Vector2 in _room.torches:
		lights.lamp(at + Vector2(0, 10), 46.0, lights.flame(), 0.34)
	add_child(lights)
	_world.y_sort_enabled = true
	add_child(_world)
	match place:
		"heroes":
			_build_heroes()
		"arena":
			_build_arena(lights)
		_:
			_build_hall(lights)
	for door: Vector2i in _room.doors:
		var at := Room.entrance(door)
		var shift: Vector2 = {Vector2i.LEFT: Vector2(14, -34), Vector2i.RIGHT: Vector2(-14, -34),
			Vector2i.UP: Vector2(0, -2), Vector2i.DOWN: Vector2(0, -30)}[door]
		var sign_words := _caption(DOOR_NAMES[DOORS[place][door]], at + shift, Color("ffe45e"))
		if _waits(DOORS[place][door]):
			_glow(at + Vector2(door) * 20)
		if APPEARS.has(DOORS[place][door]):
			_introduce(DOORS[place][door], _room_mark(at), sign_words)
	Skins.second = false
	_hero = Hero.new()
	_hero.glow = 1.0
	_hero.setup(SaveGame.data["hero"])
	_hero.position = spot if spot != Vector2.ZERO else Room.SIZE / 2 + Vector2(0, 68)
	_world.add_child(_hero)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_hero.add_child(_camera)
	_camera.make_current()
	add_child(_layer)
	_controls.hub = true
	_controls.action_pressed.connect(use)
	_layer.add_child(_controls)
	_top_bar()
	# Only a walk through a door is wiped in, not the closing of a screen.
	if _room.doors.any(func(door: Vector2i) -> bool: return Room.entrance(door) == spot):
		var fx := ScreenFx.new()
		_layer.add_child(fx)
		fx.wipe("fx-tr-iris", false, 0.3)
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	if place == "hall" and Finale.seraph_waits():
		_visit()


## The hero has met the guard and burnt. The one who once stood beside him comes, once, with a gift.
const VISIT := ["You met him. No one outlives that blow. Not by strength.",
	"We kept the Heart together, he and I. He reached for it. I did not.",
	"Take this light with you. It will hold his first blow."]
var _guest: AnimatedSprite2D

func _visit() -> void:
	_guest = AnimatedSprite2D.new()
	_guest.sprite_frames = SpriteLibrary.animations({"idle": "npc-oph-idle", "appear": "npc-oph-appear", "act": "npc-oph-act"}, ["appear", "act"])
	_guest.animation_finished.connect(_guest.play.bind(&"idle"))
	_guest.position = _hero.position + Vector2(70, -8)
	_guest.scale = Vector2.ONE * 1.5
	_guest.hide()
	_world.add_child(_guest)
	var scene := _guest.create_tween()
	scene.tween_interval(0.9)
	scene.tween_callback(func() -> void:
		_guest.show()
		_guest.play(&"appear")
		Sound.play("holy"))
	scene.tween_interval(0.8)
	scene.tween_callback(func() -> void:
		_bar.said.connect(_give, CONNECT_ONE_SHOT)
		_bar.say(VISIT.map(func(line: String) -> Array: return ["por-myst-seraph", "THE SERAPH", line])))


func _give() -> void:
	_guest.play(&"act")
	var light := _picture("fx-seraph-gift", _hero.position + Vector2(0, 6))
	light.scale = Vector2.ONE * 1.5
	light.sprite_frames.set_animation_loop(&"idle", false)
	light.animation_finished.connect(light.queue_free)
	Sound.play("heal")
	Finale.memory()["gift"] = true
	SaveGame.save()
	_said = _caption("GIFT OF THE SERAPH", _hero.position + Vector2(0, -44), Color("ffe45e"))
	get_tree().create_timer(3.0).timeout.connect(_said.queue_free)
	var going := _guest.create_tween()
	going.tween_interval(1.4)
	going.tween_property(_guest, "modulate:a", 0.0, 0.6)
	going.tween_callback(_guest.queue_free)


## Something for a new doorway to pop up as: its sign on the floor.
func _room_mark(at: Vector2) -> Node2D:
	return _picture("icon-arena", at + Vector2(0, 22))


## Whether the player has played long enough for this to be here.
static func _there(action: String) -> bool:
	return int(SaveGame.data["runs"]) >= int(APPEARS.get(action, 0))


func _build_hall(lights: Lights) -> void:
	var middle := Room.SIZE.x / 2
	lights.lamp(Vector2(middle, 150), 80.0, Color("7fe9ff"), 0.36)
	for side in [-1, 1]:
		_picture("pr-banner-2", Vector2(middle + side * 46, 160))
	var level := Difficulty.selected()
	var saved := RunSave.read()
	var portal := Vector2(middle, 164)
	if saved.is_empty() or saved.has("result"):
		_station("portal", portal, "ENTER THE DUNGEON", "PLAY", "Loadout", "Difficulty %d" % level if level > 0 else "")
	else:
		_station("portal", portal, "CONTINUE THE RUN", "PLAY", "@continue",
			"%s  %d-%d" % [Data.heroes[saved["hero_id"]]["name"], int(saved.get("lap", 0)) * 5 + saved["floor_number"], saved["stage"]])
		_station("uni-prop-shard", Vector2(middle + 92, 184), "GIVE IT UP", "END", "@abandon", "")
	# Round the walls, with room between them.
	var plans := Meta.section("blueprints").size()
	_station("pr-anvil", Vector2(84, 134), "FORGE", "FORGE", "Forge", "%d plans" % plans)
	var quests := Meta.todays_quests().filter(func(id: String) -> bool: return Meta.quest_claimable(id)).size() + int(Meta.login_ready())
	_station("pr-sign", Vector2(180, 114), "QUESTS", "ASK", "DailyQuests", "%d ready" % quests if quests > 0 else "")
	var total := Meta.achievements.size()
	var done := Meta.achievements.keys().filter(func(id: String) -> bool: return Meta.done(id)).size()
	_station("ic2-trophy", Vector2(308, 114), "TROPHIES", "SEE", "Achievements", "%d / %d" % [done, total])
	_station("pr-statue-angel", Vector2(396, 134), "TUTORIAL", "LEARN", "@tutorial", "")
	_station("it-chest-magic", Vector2(68, 238), "SHOP", "TRADE", "GemStore", "")
	_station("uni-prop-sack", Vector2(146, 256), "DAILY DEAL", "LOOK", "DailyDeal", "")
	_station("pr-altar-1", Vector2(middle + 46, 262), "ALTAR", "PRAY", "Altar", "")
	_station("uni-wall-painting", Vector2(412, 238), "RECORDS", "READ", "Leaderboard", "")


## The other heroes wait here, with what is the hero's own: colours and talents.
func _build_heroes() -> void:
	var others: Array = Data.heroes.keys().filter(func(id: String) -> bool: return id != SaveGame.data["hero"])
	var places := [Vector2(72, 140), Vector2(160, 112), Vector2(240, 84), Vector2(330, 98), Vector2(404, 224)]
	for i in others.size():
		var id: String = others[i]
		var open := Meta.unlocked(id)
		var node := _station(Skins.strip(id, "idle"), places[i], String(Data.heroes[id]["name"]).to_upper(), "PICK" if open else "UNLOCK" if Meta.heroes_open() else "LOCKED",
			"@hero:" + id if open else "@locked:" + id, "")
		node.scale = Vector2.ONE * 4.0 / 3.0
		if not open:
			node.modulate = Color(0.5, 0.45, 0.72)
	_station("uni-prop-armor", Vector2(128, 236), "WARDROBE", "DRESS", "Wardrobe",
		"%d outfits" % Skins.OUTFIT_NAMES.size())
	_station("pr-bookshelf", Vector2(288, 236), "TALENTS", "LEARN", "Talents", "")


## Its gates stay shut until the waves are made.
func _build_arena(lights: Lights) -> void:
	for x: float in [112.0, 240.0, 368.0]:
		_picture("arena-gate-opened", Vector2(x, 34))
	lights.lamp(Vector2(Room.SIZE.x / 2, 140), 90.0, Color("ffd27a"), 0.3)
	var best := int(SaveGame.data.get("arena_best", 0))
	# Past the good ending a second way opens beside the arena: the dungeon without a bottom.
	var apart := 84.0 if Endless.open() else 0.0
	if Endless.open():
		var deepest := Endless.record()
		_station("portal", Vector2(Room.SIZE.x / 2 + apart, 168), "ENDLESS", "DESCEND", "@endless",
			"Best: floor " + deepest if deepest != "" else "No bottom. One life.")
	_station("arena-point-open", Vector2(Room.SIZE.x / 2 - apart, 168), "THE ARENA", "FIGHT", "@arena",
		"Best: wave %d" % best if best > 0 else "Waves without end. One life.")


## A thing with its name over it; "note" is the progress shown under the name.
func _station(sprite: String, at: Vector2, title: String, word: String, action: String, note: String) -> AnimatedSprite2D:
	if not _there(action):
		return null
	var node := _picture(sprite, at)
	# Things are drawn small; doubled, they stand as tall as the heroes beside them.
	var grown := 1.0 if sprite.begins_with("hero-") or sprite.begins_with("room-portal") else 2.0
	node.scale = Vector2.ONE * grown
	# The name over it, the progress under its feet.
	var over := _caption(title, at + Vector2(0, -SpriteLibrary.frame(sprite).get_height() * grown - 13), Color("ffe45e"))
	if note != "":
		_caption(note, at + Vector2(0, 2), Color("aef4ff"))
	if _waits(action):
		_glow(at + Vector2(0, -SpriteLibrary.frame(sprite).get_height() * grown / 2))
	if APPEARS.has(action):
		_introduce(action, node, over)
	_stations.append({"at": at, "word": word, "action": action})
	return node


## Whether there is something to do there right now.
static func _waits(action: String) -> bool:
	var essence := int(SaveGame.data["essence"])
	var hero: String = SaveGame.data["hero"]
	match action:
		"Altar":
			return (Altar.NODES.keys() + [Altar.DEEP]).any(func(id: String) -> bool: return Altar.price(id) > 0 and Altar.price(id) <= essence)
		"DailyQuests":
			return Meta.login_ready() or Meta.todays_quests().any(func(id: String) -> bool: return Meta.quest_claimable(id))
		"Achievements":
			return Meta.unclaimed() > 0
		"Forge":
			return Meta.section("blueprints").keys().any(func(id: String) -> bool:
				return not Forge.forged(id) and Data.weapons.has(id) and Forge.FORGE_PRICE[Data.weapons[id]["rarity"]] <= essence)
		"Talents":
			var price := Talents.mastery_price(hero)
			if price > 0 and price <= essence:
				return true
			return Talents.tree(hero).values().any(func(branch: Array) -> bool:
				for row: Dictionary in branch:
					if not Talents.learnt(hero).has(row["id"]):
						return Talents.points(hero) >= int(row["cost"])
				return false)
		"@tutorial":
			return not SaveGame.data.get("tutorial_seen", false)
		"@room:heroes":
			return Meta.heroes_open() and Meta.HERO_PRICE.keys().any(func(id: String) -> bool: return not Meta.unlocked(id) and Meta.HERO_PRICE[id] <= essence)
	return false


## A soft light that breathes behind a thing, instead of words about what to do.
func _glow(at: Vector2) -> Sprite2D:
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.86, 0.45, 0.95))
	fade.set_color(1, Color(1.0, 0.86, 0.45, 0.0))
	var picture := GradientTexture2D.new()
	picture.gradient = fade
	picture.width = 68
	picture.height = 68
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	var light := Sprite2D.new()
	light.texture = picture
	light.position = at
	light.z_index = -1
	light.material = CanvasItemMaterial.new()
	light.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(light)
	var breath := light.create_tween().set_loops()
	breath.tween_property(light, "modulate:a", 0.45, 0.9).set_trans(Tween.TRANS_SINE)
	breath.tween_property(light, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	return light


## The first time a thing is there it jumps up with a flash of its own name.
func _introduce(action: String, node: Node2D, over: Label) -> void:
	var met := Meta.section("hall")
	if met.has(action):
		return
	met[action] = true
	Meta.save()
	var full := node.scale
	node.scale = Vector2.ZERO
	var jump := node.create_tween()
	jump.tween_interval(0.35)
	jump.tween_property(node, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	over.modulate = Color(3, 3, 3, 0)
	var flash := over.create_tween()
	flash.tween_interval(0.5)
	flash.tween_property(over, "modulate", Color.WHITE, 1.2)
	# The greeting light goes out again: a lasting one means work waiting.
	var greeting := _glow(node.position + Vector2(0, -16))
	get_tree().create_timer(3.0).timeout.connect(greeting.queue_free)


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
	node.offset = Vector2(0, -SpriteLibrary.body(sprite).end.y)
	node.position = at
	_world.add_child(node)
	node.play(&"idle")
	return node


func _top_bar() -> void:
	var hud := Hud.new()
	_bar = hud
	hud.menu_pressed.connect(func() -> void: chosen.emit("@menu"))
	_layer.add_child(hud)


func _physics_process(delta: float) -> void:
	_hero.step(delta, _controls.move_vector(), [])
	for door: Vector2i in _room.doors:
		var off := _hero.position - Room.entrance(door)
		if off.dot(Vector2(door)) > 13 and absf(off.dot(Vector2(door.y, door.x))) < 18:
			chosen.emit(DOORS[place][door])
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
var _bar: Control


## Puts on what the wardrobe chose and says its name over the hero.
func dressed() -> void:
	var hero: String = SaveGame.data["hero"]
	_hero.wear_outfit()
	var suit := Skins.outfit(hero)
	_hero.wear_dye(Color.TRANSPARENT if suit != "" else Skins.dye(hero))
	var text: String = Skins.OUTFIT_NAMES[suit] if suit != "" else Skins.title(hero)
	if suit == "" and Skins.worn(hero) == "" and Skins.count() == 0:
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
