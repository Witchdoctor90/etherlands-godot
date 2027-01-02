extends Node2D
## The run: five floors of two stages; rooms with fights, services and bosses.

signal finished(won: bool)
## The guard plays dead: the screen of a victory, without one.
signal feigned(known: bool)
signal pause_requested
signal interact(kind: String)

const Edge := preload("res://game/edge.gd")
const Skins := preload("res://game/skins.gd")
const Altar := preload("res://game/altar.gd")
const Weekly := preload("res://game/weekly.gd")
const Hud := preload("res://game/hud.gd")
const Meta := preload("res://game/meta.gd")
const RunSave := preload("res://game/run_save.gd")
const Room := preload("res://game/room.gd")
const Hero := preload("res://game/hero.gd")
const Enemy := preload("res://game/enemy.gd")
## How close the camera sits: 1.5 art pixels of screen for one of the room.
const ZOOM := 1.5
## The view steps back in the room of a great spirit, to take it in.
## Far enough back for the sign of a stall to be on the screen.
const ZOOM_STALL := 1.1
const ZOOM_SANCTUARY := 1.2
## Further off where a floor boss waits: its three forms fill half of the usual view.
const ZOOM_BOSS := 1.25
## The guard fills a hall: all of it has to be seen.
const ZOOM_HEART := 0.9
## How far past the room's edges the camera goes, so that a corner is not under the HUD.
const OVERSCROLL := Vector2(72, 48)
## Seconds the screen takes to close behind the hero and to open on the next room.
const WIPE_OUT := 0.16
const WIPE_IN := 0.24
## Damage of a blow with the butt of an empty weapon.
const SHOVE_DAMAGE := 8.0
## How many enemies may shoot, and how many may rush, at the same moment.
const ATTACKERS := 3
## How near the hero must stand for the action button.
const REACH := 26.0
const Cover := preload("res://game/cover.gd")
const Feel := preload("res://game/feel.gd")
const Layouts := preload("res://game/layouts.gd")
const Strikes := preload("res://game/strikes.gd")
const Forge := preload("res://game/forge.gd")
const Dummy := preload("res://game/dummy.gd")
const Part := preload("res://game/part.gd")
const Training := preload("res://game/training.gd")
const Tutorial := preload("res://game/tutorial.gd")
const Impact := preload("res://game/impact.gd")
const Difficulty := preload("res://game/difficulty.gd")
const Boss := preload("res://game/boss.gd")
const Telegraph := preload("res://game/telegraph.gd")
const Beam := preload("res://game/beam.gd")
const Finds := preload("res://game/finds.gd")
const Trials := preload("res://game/trials.gd")
const Curses := preload("res://game/curses.gd")
const HazardWeather := preload("res://game/hazard_weather.gd")
const Contract := preload("res://game/contract.gd")
const Freed := preload("res://game/freed.gd")
## Last words of a boss: so long without a tap means that the player has left the fight,
## and so long every line stays whatever they press.
const QUIET := 0.45
const LINE_LEAST := 0.9
const Arena := preload("res://game/arena.gd")
const Mastery := preload("res://game/mastery.gd")
const Projectile := preload("res://game/projectile.gd")
const Combat := preload("res://game/combat.gd")
const Reactions := preload("res://game/reactions.gd")
const Controls := preload("res://game/controls.gd")
const FloorGen := preload("res://game/floor_gen.gd")
const Minimap := preload("res://game/minimap.gd")
const Weather := preload("res://game/weather.gd")
const Hints := preload("res://game/hints.gd")
const Loot := preload("res://game/loot.gd")
const Trap := preload("res://game/trap.gd")
const ScreenFx := preload("res://game/screen_fx.gd")
const Lights := preload("res://game/lights.gd")
## Scenery is drawn quieter than what can be used or what fights.
const BACKDROP := Color(0.56, 0.59, 0.7)
## Props and effects with these words in their names give off light.
const SHINING: Array[String] = ["brazier", "campfire", "crystal", "candle", "vent", "magma", "lantern", "generator", "holo",
	"reactor", "-orb", "geode", "fireflies", "giantshroom", "rift", "torch"]
const BURSTING: Array[String] = ["explo", "-hit", "strike", "nova", "blast", "shock"]
const SPIRITS: Array[String] = ["orb", "phoenix", "cat", "tree", "seraph"]
const BOSS_DOORS: Array[String] = ["cave", "ice", "lava", "swamp", "desert"]
const TRAP_SLOTS: Array[Vector2] = [Vector2(112, 88), Vector2(368, 88), Vector2(112, 200), Vector2(368, 200), Vector2(184, 144), Vector2(296, 144)]

const FLOORS := 5
## The chance of a spirit on each of the five floors: about one run in five meets one.
const SANCTUARY := 0.045
## The chance that a stage of a dark or foggy place has one room without light.
const GLOOM := 0.5
const Unlocks := preload("res://game/unlocks.gd")
const Boons := preload("res://game/boons.gd")
const Endless := preload("res://game/endless.gd")
const WAVES := 2
## The chance that the chest after a fight holds a weapon.
const FIGHT_ARM := 0.04
## Which special door leads to a room of this type.
const Captives := preload("res://game/captives.gd")
const Cage := preload("res://game/cage.gd")
const Stall := preload("res://game/stall.gd")
const Sanctum := preload("res://game/sanctum.gd")
const Beacon := preload("res://game/beacon.gd")
const Finale := preload("res://game/finale.gd")
const BAG_COLUMNS := 7
const DOOR_KINDS := {"mini": "boss", "boss": "boss", "chest": "iron", "mystic": "magic", "secret": "magic",
	"oracle": "magic", "altar": "magic", "merchant": "wood", "smith": "wood", "alchemist": "wood", "captive": "iron"}
const CHEST_KINDS: Array[String] = ["wood", "iron", "gold", "magic", "cursed"]
## Room type -> [sprite, offset from the middle]: what stands round the one the room is for.
const COMPOSED := {
	"merchant": [["pr-candles", Vector2(-122, 22)]],
	"smith": [["pr-banner-3", Vector2(0, -52)], ["uni-prop-weapons", Vector2(-24, -40)], ["uni-prop-armor", Vector2(24, -40)],
		["pr-brazier", Vector2(-52, -14)], ["pr-brazier", Vector2(52, -14)], ["pr-anvil", Vector2(36, 8)], ["crate", Vector2(-70, 10)], ["uni-prop-sack", Vector2(-56, 16)]],
	"alchemist": [["pr-candles", Vector2(-122, 22)], ["pr-candles", Vector2(122, 22)]],
	"altar": [["pr-pillar-rune", Vector2(-68, -10)], ["pr-candles", Vector2(-42, -34)], ["pr-pillar-rune", Vector2(0, -48)],
		["pr-candles", Vector2(42, -34)], ["pr-pillar-rune", Vector2(68, -10)]],
	"chest": [["pr-statue-knight", Vector2(-58, 2)], ["pr-statue-knight", Vector2(58, 2)], ["pr-brazier", Vector2(-38, -34)],
		["pr-brazier", Vector2(38, -34)], ["pr-statue-knight", Vector2(0, -48)]],
	"secret": [["pr-trapdoor", Vector2(-48, 4)], ["pr-web", Vector2(48, 4)], ["pr-candles", Vector2(-30, -32)], ["pr-candles", Vector2(30, -32)],
		["uni-prop-scrolls", Vector2(0, -42)]],
	"captive": [["pr-table", Vector2(-58, -16)], ["pr-chair", Vector2(-78, -8)], ["pr-sconce-fire", Vector2(-30, -48)], ["pr-sconce-fire", Vector2(30, -48)],
		["uni-prop-chains", Vector2(0, -44)], ["uni-prop-hay", Vector2(58, -8)], ["pr-bones", Vector2(56, 12)]],
}
## Sprite shown in the middle of each special room.
const FEATURES := {"chest": "chest", "merchant": "npc-merchant-idle", "smith": "npc-smith-idle",
	"alchemist": "npc-alch-idle", "oracle": "npc-oracle-idle", "captive": "npc-captive-idle",
	"mystic": "npc-orb-idle", "secret": "it-coin-gold", "altar": "pr-altar-curse"}
const SCREENS := {"chest": "FloorChest", "smith": "SmithRoom",
	"oracle": "Oracle", "captive": "Captive", "mystic": "Mystic", "secret": "Secret"}

var hero_id := "knight"
var floor_number := 1
## Rounds of all the floors already behind, in the endless run.
var lap := 0
## Chosen before the run, see difficulty.gd.
var difficulty := 0
## "" for a normal run, "rush" for bosses only, "daily" for the dungeon of the day,
## "weekly" for the challenge of the week.
var mode := ""
var week := 0
var stage := 1
var cells: Dictionary
var at := Vector2i.ZERO
var coins := 0.0
## Earned by cleared rooms and kept whatever happens to the run.
var essence := 0
## The altar's second wind has been spent.
var winded := false
var xp := 0
var kills := 0
var dealt := 0.0
var bosses_slain := 0
## A true boss has fallen in this run: a mythic outfit shows its second form.
var turned := false
var _last_boss := ""
## Waves of the arena beaten in this run.
var arena_done := 0
var arena := Arena.new()
var combo := 0
var best_combo := 0
var _combo_left := 0.0
## Kills in a row that wake a rare outfit to the full.
const GLOW_AT := 8.0
var _last_weapon := ""
## Damage the hero had taken when the current boss room was entered.
## The boss that is saying its last: the camera is on it and nothing else moves.
var _farewell: AnimatedSprite2D
var _farewell_scene: Tween
## True from the moment it starts to fall.
var _farewell_falls := false
## The shard is still leaving the beaten boss.
var _farewell_changes := false
var _farewell_talk: Array = []
## How long a freed boss takes to turn to light.
const FALL_TIME := 1.5
## Seconds since the line on show (or the fall) began, and since the last tap.
var _farewell_shown := 0.0
var _farewell_calm := 0.0
var _farewell_lines := 0
## The taps of the fight have ended: from now on a tap is meant for the words.
var _farewell_settled := false
var _boss_picks := {}
var _boss_taken := 0.0
var _last_taken := 0.0
## What the hero carries in from the loadout.
var carried := ""
## The floor whose one weapon out of a chest has been given.
var arm_floor := 0
## Multiplier from blessings, the smith and allies.
var damage_bonus := 1.0
## The powers taken after floor bosses, and the floor whose power is taken.
var boons: Array[String] = []
var _boon_floor := 0
## Smith upgrades of the weapon in the hands.
var weapon_level: int:
	get:
		return _hero.levels[_hero.slot]
	set(value):
		_hero.levels[_hero.slot] = value
## Freed keepers of stalls who still owe the hero a discount (captives.gd).
var favours: Array = []

var random := RandomNumberGenerator.new()
## Row of data/biomes.csv for the current floor.
var biome: Dictionary
var combat := Combat.new()
var loot := Loot.new()
var finds := Finds.new()
var trials := Trials.new()
## Curses the hero has taken on.
var curses: Array = []
## The bet held: "" none yet, its id while it stands, then "done" or "failed".
var contract := ""
## What the standing bet is measured from.
var bet := {}
var pact := Contract.new()
var event: Node2D
var keys := 0
var _hud := Hud.new()
var _bag := GridContainer.new()
var _bag_size := 0
var _shrine: Node2D
var _shrine_kind := ""
var traps: Array = []
var screen_fx := ScreenFx.new()
var lights: Node2D
var second_life := false
## The one spirit of this run has been placed on the map.
var spirit_met := false
## The cat holds the merchants to half price for the rest of the run.
var half_price := false
## The old tree mends the hero after every fight.
var rooted := false
var _lever: Node2D
var _chests: Array = []
var _top_door: AnimatedSprite2D
var _top_door_kind := ""
var _was_locked := false
var _buffs := HBoxContainer.new()
var _buff_key := ""
var _mark := AnimatedSprite2D.new()
var _fx_wait := 0.0
var _range: AnimatedSprite2D
const SIGHTS := {"double": "cr-circle", "auto": "cr-circle", "dragon": "cr-circle", "sonic": "cr-circle", "burst": "cr-dot", "pistol": "cr-classic", "smg": "cr-dot", "minigun": "cr-dot", "shotgun": "cr-circle", "bow": "cr-bracket",
	"crossbow": "cr-bracket", "rocket": "cr-diamond", "swarm": "cr-diamond", "mine": "cr-diamond", "sniper": "cr-sniper",
	"beam": "cr-sniper", "staff": "cr-arcane", "wand": "cr-arcane", "orb": "cr-arcane", "tome": "cr-arcane", "spirit": "cr-arcane",
	"plasma": "cr-plasma"}
var _npc: AnimatedSprite2D
## One frame of the ray, for the lines of beams and lightning.
var _beam: Texture2D
var _room: Room
var _world: Node2D
var _hero := Hero.new()
var _controls := Controls.new()
var _camera := Camera2D.new()
var _enemies: Array = []
var _shots: Array = []
var _enemy_shots: Array = []
var _boss: Boss
var _waves_left := 0
var _next_wave := 0.0
var _feature: Node2D
## The bars around a prisoner, in the room that has one.
var _cage: Node2D
## What the action button would use now, empty when nothing.
var _focus: Dictionary = {}
var hints := Hints.new()
var _buzz_free := 0
var _prompt := Label.new()
## Prices and what is on offer; set by the app.
var services: RefCounted
## The stall of the merchant or the alchemist, in their rooms only.
var _stall: Node2D
## Sprites that wear a beacon now.
var _marked: Array = []
## Those of them that cannot be opened for want of a key.
var _shut: Array = []
## What this fight has earned so far; it comes out of the chest at its end.
var spoils: Dictionary = {}
var _reward: AnimatedSprite2D
var _reward_wait := 0.0
var _portal: Node2D
var cover := Cover.new()
var feel := Feel.new()
var _ability_buffer := 0.0
## The portal opens after a moment, and only for a hero who walks into it.
var _portal_wait := 0.0
var _portal_armed := false
## The sprites of those walking along, nearest the hero first.
var _layer := CanvasLayer.new()
var _weather := Weather.new()
var _floor_layer: Node2D
var _map := Minimap.new()
## Only in the training room: its panel and the weapons to try.
var _training: Control
var _tutorial: Control
## The last words of the guided run have been read: back to the hall.
signal tutorial_ended
## Reactions set off so far; the tutorial waits for one.
var reacted := 0
var _weapon_list: Array = []
var _time := 0.0
var _done := false
## Set by the trainer of debug builds only; never saved.
var cheat_frozen := false
var cheat_foe_health := 1.0
## The trainer was opened in this run, so its numbers say nothing about the balance.
var trained := false
## Set before the run enters the tree to take it up where it stood; empty starts anew.
var resume_data: Dictionary = {}
var run_id := ""
var revived := false
## The day whose dungeon a daily run walks.
var day := ""
## The powers offered after a boss, so that a restart does not roll them again.
var boon_offer: Dictionary = {}
## Powers struck from the pool for this run, and how many times an offer was rolled anew.
var banished: Array = []
var rerolls := 0
## Foes already shocked by the dash that is going on.
var _shocked: Array = []
var _ember_at := Vector2.INF
var _thorns_due := false
## Chance that a wave brings an elite: on the first floor and after it.
const ELITE_CHANCE := [0.15, 0.4]
## How long a perfect dodge slows everyone else, and by how much.
const SLOWMO_TIME := 0.6
const SLOWMO_PACE := 0.35
## The share of its health a foe loses when thrown into something solid.
const SLAM_SHARE := 0.15
const PIT_SHARE := 0.35
## A combo pays at every fifth kill: coins, then energy, then a hurry, and round again.
const COMBO_STEP := 5
const COMBO_TIME := 3.0
var _slowmo := 0.0
## Foes at once that make a fight heavy.
const HEAVY_CROWD := 6
var _heavy := false
## Warnings lying on the floor.
var _tells: Array = []
## The side the hero walked into this room from, and the counts at that moment.
var _from := Vector2i.ZERO
## The way out that is waiting for the screen to close, and the transition it closed with.
var _leaving := Callable()
## The end of the run, once the hero is on the way to the guard (game/finale.gd).
var finale: Finale
var _leaving_left := 0.0
var _leaving_wipe := ""
var _entry: Dictionary = {}

## Plain numbers and lists of the run and of the hero that go into the file as they are.
const KEPT: Array[String] = ["hero_id", "mode", "difficulty", "floor_number", "stage", "at", "coins", "xp", "kills", "dealt",
	"bosses_slain", "best_combo", "_time", "keys", "damage_bonus", "favours", "second_life", "_boon_floor", "carried",
	"run_id", "revived", "day", "boon_offer", "_from", "essence", "winded", "banished", "rerolls",
	"curses", "contract", "bet", "week", "arm_floor", "arena_done", "lap", "trained", "spirit_met", "half_price", "rooted", "turned"]
const HERO_KEPT: Array[String] = ["max_hp", "hp", "max_energy", "energy", "speed", "armor", "crit", "lifesteal", "power",
	"greed", "rate_bonus", "cooldown_cut", "block_time", "regen", "energy_regen", "magnet", "energy_scale", "heal_scale",
	"slot", "taken", "dash_scale", "healed"]


func _ready() -> void:
	Skins.second = bool(resume_data.get("turned", false))
	if mode == "training":
		_open_training()
		return
	if mode == "tutorial":
		_open_tutorial()
		return
	# The dungeon of the day is the same for everyone.
	difficulty = 0 if mode in ["daily", "weekly", "arena", "endless"] else Difficulty.selected()
	random.randomize()
	RenderingServer.set_default_clear_color(Color(0.07, 0.06, 0.11))
	# The sheets of the floor before are let go of.
	SpriteLibrary.forget()
	combat.run = self
	loot.run = self
	feel.run = self
	_hero.setup(hero_id)
	_hero.equip(Data.heroes[hero_id]["weapon"] if mode in ["daily", "weekly"] else Meta.start_weapon(hero_id))
	_hero.max_hp *= Difficulty.max_health(difficulty)
	_hero.hp = _hero.max_hp
	_hero.heal_scale = Difficulty.healing(difficulty) * (1.0 + Altar.total("healing"))
	carried = Meta.data().get("carry", "potion")
	Engine.max_fps = Meta.setting("fps")
	_hero.died.connect(_on_died)
	_hero.landed.connect(func() -> void: effect("dec-fx-land", _hero.position))
	_hero.perfected.connect(_on_perfect)
	_hero.burnt.connect(func() -> void: screen_fx.flash("fx-flash-damage"))
	_hero.hurt_taken.connect(func() -> void:
		_thorns_due = boons.has("thorns")
		screen_fx.flash("fx-flash-damage")
		effect("fx-blood", _hero.position + Vector2(0, -8))
		_lay("dec-fx-hit", _hero.position))
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_hero.add_child(_camera)
	_build_hud()
	if resume_data.is_empty():
		run_id = "%d-%d" % [int(Time.get_unix_time_from_system()), randi()]
		day = Meta.day()
		week = Weekly.week() if mode == "weekly" else 0
		_reseed([0])
		coins = Altar.total("coins")
		_take_up_rules()
		# These two start with a better second weapon.
		if mode != "":
			_hero.give(loot.roll_weapon(1, _hero.weapons, "rare"))
		if rule("armed"):
			_hero.give(loot.roll_weapon(1, _hero.weapons, "epic"))
		_new_stage()
		if mode == "weekly":
			toast("This week: " + Weekly.named(week))
	else:
		_restore(resume_data)
	screen_fx.wipe("fx-tr-iris", false, WIPE_IN * 1.5)


## The guided run: fixed rooms of the dungeon, nothing of it kept.
func _open_tutorial() -> void:
	difficulty = 0
	random.seed = 7
	RenderingServer.set_default_clear_color(Color(0.07, 0.06, 0.11))
	combat.run = self
	loot.run = self
	feel.run = self
	_hero.setup(hero_id)
	_hero.equip(Data.heroes[hero_id]["weapon"])
	carried = ""
	Engine.max_fps = Meta.setting("fps")
	_hero.hurt_taken.connect(func() -> void: screen_fx.flash("fx-flash-damage"))
	_hero.perfected.connect(_on_perfect)
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_hero.add_child(_camera)
	_build_hud()
	biome = Data.biomes.values().filter(func(row: Dictionary) -> bool: return row["id"] == "dungeon")[0]
	cells = Tutorial.rooms()
	_tutorial = Tutorial.new()
	_tutorial.run = self
	_layer.add_child(_tutorial)
	_enter(Vector2i.ZERO, Vector2i.LEFT)
	screen_fx.wipe("fx-tr-iris", false, WIPE_IN)


## The training room: one empty hall, three straw foes and any weapon the player has held.
func _open_training() -> void:
	difficulty = 0
	random.seed = 1
	RenderingServer.set_default_clear_color(Color(0.07, 0.06, 0.11))
	combat.run = self
	loot.run = self
	feel.run = self
	_hero.setup(hero_id)
	carried = ""
	Engine.max_fps = Meta.setting("fps")
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_hero.add_child(_camera)
	_build_hud()
	biome = Data.biomes.values().filter(func(row: Dictionary) -> bool: return row["id"] == "dungeon")[0]
	# One door, back to the hall; the cell behind it only says what kind of door.
	cells = {Vector2i.ZERO: {"type": "start", "doors": [Vector2i.LEFT], "cleared": true, "visited": false, "used": false, "plan": "open"},
		Vector2i.LEFT: {"type": "start", "doors": [], "cleared": true, "visited": false, "used": false, "plan": "open"}}
	_enter(Vector2i.ZERO, Vector2i.LEFT)
	cover.clear()
	var middle := Vector2(Room.SIZE.x * 0.4, Room.SIZE.y / 2)
	for spot: Vector2 in [Vector2(0, 8), Vector2(-36, -16), Vector2(36, -16)]:
		var dummy := Dummy.new()
		_add_enemy(dummy)
		dummy.stand(middle + spot)
	_map.hide()
	_weapon_list = [String(Data.heroes[hero_id]["weapon"])]
	for id: String in Meta.seen("weapons"):
		if Data.weapons.has(id) and not _weapon_list.has(id):
			_weapon_list.append(id)
	_weapon_list.sort_custom(func(a: String, b: String) -> bool: return Forge.RANKS.find(Data.weapons[a]["rarity"]) < Forge.RANKS.find(Data.weapons[b]["rarity"]))
	_training = Training.new()
	_training.changed.connect(_next_weapon)
	_layer.add_child(_training)
	_take_weapon(Meta.start_weapon(hero_id))
	screen_fx.wipe("fx-tr-iris", false, WIPE_IN)


func _next_weapon(step: int) -> void:
	_take_weapon(_weapon_list[posmod(_weapon_list.find(_hero.weapon["id"]) + step, _weapon_list.size())])


func _take_weapon(id: String) -> void:
	_hero.equip(id)
	_last_weapon = id
	_training.show_weapon(_hero.weapon["name"], Hud.RARITY.get(_hero.weapon["rarity"], Color.WHITE))


## Keeps the hero fresh and hands the panel what the straw foes have taken.
func _step_training(delta: float) -> void:
	_hero.hp = _hero.max_hp
	_hero.energy = _hero.max_energy
	var taken := 0.0
	for enemy in _enemies:
		if enemy is Dummy:
			taken += enemy.taken
			enemy.taken = 0.0
	_training.add(taken, delta)


## Everything needed to stand in this room again. A fight starts over on return, so its
## kills are not counted; health, energy and what was spent stay as they are now.
func snapshot() -> Dictionary:
	var data := {}
	for key: String in KEPT:
		data[key] = get(key)
	if fighting():
		data.merge(_entry, true)
	var hero := {"weapons": Array(_hero.weapons), "levels": Array(_hero.levels), "items": Array(_hero.items)}
	for key: String in HERO_KEPT:
		hero[key] = _hero.get(key)
	data["hero"] = hero
	data["boons"] = Array(boons)
	data["biome"] = biome["id"]
	data["seed"] = random.seed
	data["state"] = random.state
	var rooms: Dictionary = cells.duplicate(true)
	rooms[at]["arms"] = loot.arms_left()
	data["cells"] = rooms
	data["floor_items"] = [] if fighting() else loot.pickups.map(func(entry: Array) -> Array: return [entry[1], entry[0].position, entry[2]])
	return data


## Writes the run to disk; a dead or finished hero is written by the app instead.
func checkpoint() -> void:
	# Whoever leaves during the last words of a boss has beaten it all the same.
	_settle_farewell()
	if not mode in ["training", "tutorial"] and not _done and _hero.hp > 0:
		RunSave.write(snapshot())


func _restore(data: Dictionary) -> void:
	for key: String in KEPT:
		set(key, data.get(key, get(key)))
	boons.assign(data["boons"])
	random.seed = data["seed"]
	random.state = data["state"]
	biome = Data.biomes.values().filter(func(row: Dictionary) -> bool: return row["id"] == data["biome"])[0]
	_weather.sprite = biome["weather"]
	cells = data["cells"]
	var hero: Dictionary = data["hero"]
	_hero.weapons.assign(hero["weapons"])
	_hero.levels.assign(hero["levels"])
	_hero.items.assign(hero["items"])
	for key: String in HERO_KEPT:
		_hero.set(key, hero.get(key, _hero.get(key)))
	_hero.equip(_hero.weapons[_hero.slot])
	_enter(at, _from)
	for item: Array in data["floor_items"]:
		loot.drop(item[0], item[1], item[2])


## A rule of the week's challenge holds in this run.
func rule(id: String) -> bool:
	return mode == "weekly" and id in Weekly.rules(week)


## The rules that change the hero once, at the start; the rest are asked as the run goes.
func _take_up_rules() -> void:
	if rule("purse"):
		coins += 150
	if rule("brute"):
		damage_bonus *= 1.4
	if rule("glass"):
		_hero.max_hp = roundf(_hero.max_hp * 0.6)
		_hero.hp = _hero.max_hp
	if rule("drought"):
		_hero.heal_scale *= 0.5
	if rule("thirst"):
		_hero.max_energy = roundf(_hero.max_energy * 0.6)
		_hero.energy = _hero.max_energy


## Health of a foe, against its row.
func _toughness() -> float:
	return Difficulty.health(difficulty) * (1.5 if rule("titans") else 1.0)


## In the daily run everything that shapes a room follows from the date.
func _reseed(place: Array) -> void:
	if mode == "daily":
		random.seed = hash([day] + place)
	elif mode == "weekly":
		random.seed = hash([week, "week"] + place)


# --- stages and rooms ---

func _new_stage() -> void:
	_reseed([floor_number, stage])
	if stage == 3:
		cells = {Vector2i.ZERO: {"type": "heart", "doors": [], "plan": "open", "cleared": false, "visited": false, "used": false}}
		at = Vector2i.ZERO
		_enter(at, Vector2i.ZERO)
		return
	if stage == 1:
		var choices: Array = Data.biomes.values().filter(func(row: Dictionary) -> bool: return int(row["tier"]) == floor_number)
		biome = choices[random.randi() % choices.size()]
		_weather.sprite = biome["weather"]
	if mode == "arena":
		cells = {Vector2i.ZERO: {"type": "arena", "doors": [], "plan": "open", "cleared": false, "visited": false, "used": false}}
	else:
		cells = FloorGen.arena(random, stage) if mode == "rush" else FloorGen.generate(random, stage, _meets_spirit())
	_brighten()
	at = Vector2i.ZERO
	# The freed alchemist opens on the next floor: the first room of a stranger there is hers.
	if "alchemist" in favours and stage == 1:
		var spare: Array = cells.keys().filter(func(cell: Vector2i) -> bool: return cells[cell]["type"] in FloorGen.SERVICES)
		if not spare.is_empty():
			cells[spare[0]]["type"] = "alchemist"
	_enter(at, Vector2i.ZERO)


## A great spirit is met once in a run at most, and in most runs never.
func _meets_spirit() -> bool:
	# Nor where the freed alchemist has promised to open: there is room for one of them.
	if spirit_met or stage != 1 or "alchemist" in favours or random.randf() >= SANCTUARY:
		return false
	spirit_met = true
	return true


## Darkness and fog are a surprise and no habit: one room of a stage at most, and not of every stage.
func _brighten() -> void:
	if not biome["event"] in ["dark", "fog"]:
		return
	var left := 1 if random.randf() < GLOOM else 0
	for cell: Vector2i in cells:
		if cells[cell].get("event", false):
			cells[cell]["event"] = left > 0
			left -= 1


## Builds the room at a grid cell; "from" is the side the hero walks in through.
func _enter(cell: Vector2i, from: Vector2i) -> void:
	_drop_scenes()
	if _room:
		loot.collect_all()
		cells[at]["arms"] = loot.arms_left()
	at = cell
	_from = from
	_entry = {"xp": xp, "kills": kills, "dealt": dealt, "bosses_slain": bosses_slain}
	var info: Dictionary = cells[cell]
	info["visited"] = true
	if _world:
		_world.remove_child(_hero)
		_world.queue_free()
		_room.queue_free()
	_boss_taken = _hero.taken
	_hero.aegis = boons.has("aegis")
	_enemies.clear()
	_shots.clear()
	_enemy_shots.clear()
	_tells.clear()
	combat.clear()
	loot.clear()
	feel.clear()
	cover.clear()
	cover.run = self
	finds.run = self
	trials.run = self
	pact.run = self
	_shrine = null
	_lever = null
	traps.clear()
	_chests.clear()
	_top_door = null
	_npc = null
	_stall = null
	_marked.clear()
	_boss = null
	_feature = null
	_cage = null
	_focus = {}
	_reward = null
	spoils = {"coins": 0.0, "items": [], "weapon": false}
	_portal = null
	_room = Room.new()
	var door_kinds := {}
	for direction: Vector2i in info["doors"]:
		var next: String = cells[cell + direction]["type"]
		if DOOR_KINDS.has(next):
			door_kinds[direction] = DOOR_KINDS[next]
		# A boss behind a door is named now, so that its heavy sheets load before it is met.
		if next in ["mini", "boss"] and not cells[cell + direction]["cleared"]:
			_ready_boss(next)
	_warm_foes()
	var plan := Layouts.build(info["plan"], hash([floor_number, stage, cell, info["plan"], random.seed]))
	var shape: Dictionary = Arena.look() if mode == "arena" else Sanctum.ground(biome) if info["type"] in ["mystic", "oracle", "heart"] else biome
	_room.kept.assign(plan["crates"] + plan["barrels"])
	_room.setup(info["doors"], hash([floor_number, stage, cell, shape["id"]]), shape, info["type"] in ["mini", "boss"], door_kinds, plan["walls"], plan["pits"])
	add_child(_room)
	# Remains and stains lie under everyone.
	_floor_layer = Node2D.new()
	_room.add_child(_floor_layer)
	if not lights:
		lights = Lights.new()
		lights.run = self
		add_child(lights)
	lights.begin(shape["id"])
	for at: Vector2 in _room.torches:
		lights.lamp(at + Vector2(0, 10), 46.0, lights.flame(), 0.34)
	_world = Node2D.new()
	_world.y_sort_enabled = true
	add_child(_world)
	_hero.position = Room.SIZE / 2 if from == Vector2i.ZERO else Room.entrance(from)
	_world.add_child(_hero)
	_mark = AnimatedSprite2D.new()
	_mark.sprite_frames = SpriteLibrary.animations({"idle": "cr-lock"})
	_mark.visible = false
	_world.add_child(_mark)
	_mark.play(&"idle")
	_range = _sprite("cr-range", Vector2.ZERO)
	_range.offset = Vector2.ZERO
	_range.visible = false
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 8)
	_prompt.add_theme_color_override("font_color", Color("ffe45e"))
	_prompt.add_theme_color_override("font_outline_color", Color("0b0816"))
	_prompt.add_theme_constant_override("outline_size", 3)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.size = Vector2(120, 12)
	_prompt.z_index = 20
	_prompt.visible = false
	_world.add_child(_prompt)
	_add_top_door(info, cell)
	var stand := Rect2(Vector2(Stall.TILES.position) * 16.0, Vector2(Stall.TILES.size) * 16.0).grow(24.0)
	for item: Array in _room.decor:
		if not info["type"] in ["merchant", "alchemist"] or not stand.has_point(item[1]):
			_scenery(item[0], item[1])
	_hero.sight = _room.sees
	_hero.position = _room.free_near(_hero.position)
	var gone: Dictionary = info.get("cleared_cover", {})
	for barrel: bool in [false, true]:
		for spot: Vector2i in plan["barrels" if barrel else "crates"]:
			if not gone.has(spot) and not _room.ponds.any(func(pond: Rect2) -> bool: return pond.grow(4).has_point((Vector2(spot) + Vector2(0.5, 0.5)) * 16)):
				cover.place(spot, barrel)
	_camera.reset_smoothing()
	_furnish(info, hash([floor_number, stage, cell, "furniture"]))
	finds.furnish(info, hash([floor_number, stage, cell, "finds"]))
	finds.signs()
	for left: Array in info.get("arms", []):
		loot.place_weapon(left[0], left[1])
	if info.has("reward"):
		_place_reward(info["reward"]["spot"])
	_reseed([floor_number, stage, cell])
	var type: String = info["type"]
	_waves_left = (Endless.WAVES if rule("onslaught") or mode == "endless" else Difficulty.waves(difficulty)) if type == "fight" and not info["cleared"] else 0
	_next_wave = 0.4
	arena.run = self
	if type == "arena":
		arena.begin()
	if type in ["mini", "boss"]:
		if info["cleared"]:
			_add_portal()
		else:
			_spawn_boss(type, _ready_boss(type))
	if type == "captive" and not info.has("who"):
		var waiting := Captives.waiting(favours, floor_number == FLOORS and mode != "endless")
		info["who"] = waiting[random.randi() % waiting.size()] if not waiting.is_empty() else ""
	if FEATURES.has(type):
		info["cleared"] = true
		var picture: String = FEATURES[type]
		if type == "chest":
			picture = chest_sprite(info["used"])
		if type in ["mystic", "oracle"]:
			picture = _sanctuary(info)
		if type == "captive":
			# Nobody left to hold: the cage stands open and empty.
			if info["who"] == "":
				info["used"] = true
			picture = Captives.ALL[info["who"] if info["who"] != "" else "merchant"]["sprite"]
		_add_feature(picture)
		if type == "captive":
			_cage = Cage.new()
			_cage.position = _feature.position + Vector2(0, 1)
			_cage.lift = 1.0 if info["used"] else 0.0
			_world.add_child(_cage)
		if type == "chest" and info["used"]:
			_opened(_feature, false)
		if type in ["merchant", "smith", "alchemist", "captive"]:
			_npc = _feature
			_npc.sprite_frames = SpriteLibrary.animations({"idle": picture, "act": picture.replace("-idle", "-act")}, ["act"])
			_npc.animation_finished.connect(_npc.play.bind(&"idle"))
			_npc.play(&"idle")
		if type in ["merchant", "alchemist"]:
			_stall = Stall.new()
			_stall.kind = type
			_stall.run = self
			# A favour is paid here, and holds for this stall alone.
			if type in favours:
				favours.erase(type)
				info["favour"] = true
			_stall.build(_feature)
			if _room.blocked(_hero.position):
				_hero.position = Stall.PLACE + Vector2(0, 40)
		if type in ["mystic", "oracle"]:
			_npc = _feature
			# Low enough that its head is on the screen of whoever stands before it.
			_npc.position += Vector2(0, 20)
			# Twice the size of any man: there is no mistaking what has been met.
			_npc.scale = Vector2.ONE * 2.0
			_npc.sprite_frames = SpriteLibrary.animations({"idle": picture, "appear": picture.replace("-idle", "-appear"), "act": picture.replace("-idle", "-act")}, ["appear", "act"])
			_npc.animation_finished.connect(_npc.play.bind(&"idle"))
			_npc.play(&"appear")
			Sound.play("magic")
		if info["used"] and type in ["captive", "secret"]:
			_feature.hide()
	if type == "start":
		info["cleared"] = true
	trials.begin(info)
	pact.begin(info)
	var zoom := Vector2.ONE * (ZOOM_SANCTUARY if type in ["mystic", "oracle"] else ZOOM_STALL if _stall else ZOOM_BOSS if type == "boss" else ZOOM_HEART if type == "heart" else ZOOM)
	if _camera.zoom != zoom:
		_camera.create_tween().tween_property(_camera, "zoom", zoom, 0.6).set_trans(Tween.TRANS_SINE)
	event = HazardWeather.new()
	event.run = self
	_world.add_child(event)
	if info.get("event", false) and info["type"] == "fight" and not info["cleared"]:
		event.begin(biome["event"])
	if type == "heart":
		finale = Finale.new()
		add_child(finale)
		finale.begin(self)
	_room.set_locked(_waves_left > 0 or _boss != null)
	_was_locked = not _room.locked
	_update_door()
	if _boss and not finale:
		_boss_entrance()
	if finale:
		_map.hide()
	if _tutorial:
		_map.hide()
		_tutorial.begin(cell.x)
	_map.keys = keys
	_map.show_map(cells, at)
	checkpoint()


## Whoever is taken elsewhere in the middle of a scene leaves it behind: nothing of it may go on in
## the next room. Only the trainer does so; on foot every scene ends by itself first.
func _drop_scenes() -> void:
	if _leaving.is_valid():
		_leaving = Callable()
		screen_fx.wipe(_leaving_wipe, false, WIPE_IN)
	if _farewell:
		_hud.say([])
		_end_farewell()
	if finale:
		finale.leave()
		finale = null
		_map.show()


## Chests grow richer floor by floor.
func chest_sprite(open: bool) -> String:
	var kind: String = CHEST_KINDS[clampi(floor_number - 1, 0, 4)]
	if biome["id"] in ["tech", "void"]:
		kind = "tech"
	elif kind == "magic":
		kind = "cursed" if biome["id"] == "sunken" else "gold"
	return "room-chest-%s-%s" % [kind, "open" if open else "idle"]


## The big door over the upper way out: it rises shut in a fight and opens afterwards.
func _add_top_door(info: Dictionary, cell: Vector2i) -> void:
	if not Vector2i.UP in info["doors"]:
		return
	var next: String = cells[cell + Vector2i.UP]["type"]
	_top_door_kind = "room-door-" + DOOR_KINDS.get(next, "vault" if biome["id"] in ["tech", "hoard"] else "stone")
	if next in ["mini", "boss"] and biome["id"] in BOSS_DOORS:
		_top_door_kind = "room-bdoor-" + biome["id"]
	_top_door = AnimatedSprite2D.new()
	_top_door.sprite_frames = SpriteLibrary.animations({"closed": _top_door_kind + "-closed", "open": _top_door_kind + "-open",
		"opened": _top_door_kind + "-opened"}, ["open"])
	_top_door.position = Vector2(Room.SIZE.x / 2, 16)
	_top_door.z_index = -1
	_top_door.animation_finished.connect(_top_door.play.bind(&"opened"))
	_world.add_child(_top_door)


func _update_door() -> void:
	if _room.locked == _was_locked:
		return
	_was_locked = _room.locked
	if _top_door:
		_top_door.play(&"closed" if _room.locked else &"open")
	Sound.play("door")


## The hall of a spirit round its place in the middle; returns the picture of the spirit.
func _sanctuary(info: Dictionary) -> String:
	var spirit: String = "oracle"
	if info["type"] == "mystic":
		if not info.has("spirit"):
			info["spirit"] = SPIRITS[random.randi() % SPIRITS.size()]
		spirit = info["spirit"]
	var hall := Sanctum.new()
	_room.add_child(hall)
	hall.build(self, _room, spirit)
	return "npc-%s-idle" % ("oph" if spirit == "seraph" else spirit)


## A small animation of the pack's UI set where something good happens to the hero.
func feedback(sprite: String) -> void:
	var picture := effect(sprite, _hero.position + Vector2(0, -16))
	picture.z_index = 15
	# Some of these loop in the pack; here each plays once.
	picture.sprite_frames.set_animation_loop(&"idle", false)


func _boss_entrance() -> void:
	if cells[at]["type"] == "boss":
		pact.boss_began()
	# The bar names the boss; the guided run has its own words up.
	if mode != "tutorial":
		_hud.banner("ui-hud-warning")
	Sound.play("bossroar")
	if _top_door:
		effect("room-gate-raise", _top_door.position)


## Traps, the lever that stops them and small chests of fight rooms.
func _add_hazards(info: Dictionary, dice: RandomNumberGenerator) -> void:
	var pool: Array = Data.traps.keys().filter(func(id: String) -> bool: return biome["id"] in Data.traps[id]["biomes"].split("|"))
	var slots := TRAP_SLOTS.duplicate()
	var count := dice.randi_range(0, 2 + floor_number / 3)
	for i in count:
		if pool.is_empty() or slots.is_empty():
			break
		var where: Vector2 = slots.pop_at(dice.randi() % slots.size())
		if _room.blocked(where) or _room.pit(where) or _room.ponds.any(func(pond: Rect2) -> bool: return pond.grow(8).has_point(where)):
			continue
		var trap := Trap.new()
		trap.setup(self, pool[dice.randi() % pool.size()], where, dice.randf() * 3)
		trap.z_index = -1
		trap.off = info.get("disarmed", false)
		traps.append(trap)
		info["traps"] = true
		_world.add_child(trap)
	if traps.size() > 1 and dice.randf() < 0.6:
		var kind: String = ["room-lever", "room-plate", "room-button-red", "room-button-cyan"][dice.randi() % 4]
		_lever = _large(kind, _room.free_near(Vector2(Room.SIZE.x - 40, Room.SIZE.y / 2 + 36)))
		_lever.stop()
		_lever.frame = _lever.sprite_frames.get_frame_count(&"idle") - 1 if info.get("disarmed", false) else 0
	if dice.randf() < 0.22 and not info.get("small_chest_open", false):
		var tier: int = clampi(floor_number - 1, 0, 4)
		var chest := _large("it-chest-" + CHEST_KINDS[tier], _room.free_near(Vector2(56, Room.SIZE.y / 2 + 36)))
		_chests.append([chest, CHEST_KINDS[tier]])


## Small old art of things to be used is drawn larger, or it is lost beside the hero.
func _large(id: String, where: Vector2) -> AnimatedSprite2D:
	var node := _sprite(id, where)
	node.scale = Vector2.ONE * 1.5
	return node


func _step_room_objects(delta: float) -> void:
	for trap: Node2D in traps:
		trap.step(delta)
	var info: Dictionary = cells[at]
	if _lever and not info.get("disarmed", false) and _hero.position.distance_to(_lever.position) < 14:
		info["disarmed"] = true
		_lever.play(&"idle")
		_lever.sprite_frames.set_animation_loop(&"idle", false)
		for trap: Node2D in traps:
			trap.off = true
		Sound.play("click")
		toast("Traps disarmed")


func _add_shrine(kind: String) -> void:
	_shrine_kind = kind
	_shrine = _sprite("room-shrine-%s-idle" % kind, _dry(Room.SIZE / 2 + Vector2(52, 0)))


func _use_shrine(info: Dictionary) -> void:
	match _shrine_kind:
		"heal":
			if _hero.hp >= _hero.max_hp:
				return
			_hero.heal(_hero.max_hp * 0.2)
			Sound.play("heal")
			effect("fx-heal", _hero.position + Vector2(0, -10))
			toast("Healing shrine")
		"curse":
			if not _take_curse():
				return
		"gamble":
			if coins < 30:
				return
			coins -= 30
			Sound.play("buy")
			loot.drop(loot.roll_passive(floor_number) if random.randf() < 0.3 else loot.pick(["coin", "gem", "potion"]), _shrine.position + Vector2(0, 26))
			toast("The dice are cast")
	_shrine.sprite_frames = SpriteLibrary.animations({"idle": "room-shrine-%s-use" % _shrine_kind}, ["idle"])
	_shrine.play(&"idle")
	_shrine = null
	info["shrine"] = ""


func _take_curse() -> bool:
	var curse := _shrine_curse()
	if curse == "":
		return false
	Curses.apply(self, curse)
	Sound.play("curse")
	screen_fx.flash("fx-crack")
	toast(Curses.words(curse))
	return true


## The curse of this room, taken after its terms were read.
func accept_curse() -> void:
	var info: Dictionary = cells[at]
	if info["type"] == "altar" and not info["used"]:
		_take_curse()
		use_feature()
	elif _shrine:
		_use_shrine(info)


## Which curse the shrine or altar of this room holds.
func _shrine_curse() -> String:
	return Curses.pick(curses, hash([random.seed, floor_number, stage, at]))


## What the music should sound like. A fight that has turned heavy stays so to its end.
func _score() -> void:
	var fight := mode != "training" and (_waves_left > 0 or not _enemies.is_empty())
	var now := _wonder()
	if _boss:
		if finale:
			now = "rage" if _boss.phase in [2, 3] else "final"
		elif cells[at]["type"] != "boss":
			now = "heavy"
		elif floor_number == FLOORS:
			now = "final"
		else:
			now = "rage" if _boss.phase > 1 else "boss"
	elif fight:
		# Heavier from a crowd, lighter again only once it has well thinned out.
		_heavy = _enemies.size() >= (HEAVY_CROWD - 2 if _heavy else HEAVY_CROWD) \
			or _enemies.any(func(enemy: Node2D) -> bool: return enemy.elite != "")
		now = "heavy" if _heavy else "fight"
	if not fight:
		_heavy = false
	Sound.mood(now, _hero.hp < _hero.max_hp * 0.3, biome["id"], floor_number - 1)


## The mood of a room with nothing to fight: wondrous places have their hymns.
func _wonder() -> String:
	if mode == "training":
		return "menu"
	var type: String = cells[at]["type"]
	if type == "start" and floor_number == FLOORS:
		return "summit"
	return {"mystic": "mystic", "oracle": "lost", "secret": "lost", "altar": "altar"}.get(type, "calm")


## Tints, small puffs under walking feet and the status icons of the HUD.
func _atmosphere(delta: float) -> void:
	var tint := ""
	if _hero.hp < _hero.max_hp * 0.3:
		tint = "fx-vig-hurt"
	elif _hero.energy < maxf(_hero.weapon["energy"] * _hero.energy_scale, _hero.max_energy * 0.15):
		tint = "fx-vig-frost"
	elif _hero.blinded():
		tint = "fx-vig-dark"
	screen_fx.tint(tint)
	_fx_wait -= delta
	if _fx_wait <= 0 and _hero.velocity.length() > 10:
		_fx_wait = 0.3
		effect(["dec-fx-walk", "fx-dust", "dec-fx-smoke"][random.randi() % 3], _hero.position)
		for pond in _room.ponds:
			if pond.grow(20).has_point(_hero.position):
				Sound.play("lava" if biome["id"] == "lava" else "water")
	var sight: String = SIGHTS.get(_hero.weapon["template"], "cr-lock")
	if _mark.get_meta(&"sight", "") != sight:
		_mark.set_meta(&"sight", sight)
		_mark.sprite_frames = SpriteLibrary.animations({"idle": sight})
		_mark.play(&"idle")
	_range.visible = _hero.weapon["kind"] == "zone" and _hero.target != null
	if _range.visible and is_instance_valid(_hero.target):
		_range.position = _hero.target.position
	_mark.visible = _hero.target != null and is_instance_valid(_hero.target)
	if _mark.visible:
		_mark.position = _hero.target.position + Vector2(0, -_hero.target.chest)


func _props(role: String) -> Array:
	return Data.props.values().filter(func(row: Dictionary) -> bool: return row["role"] == role).map(
		func(row: Dictionary) -> String: return row["id"])


## Furniture of a room: things to smash, lights, statues and the pieces of special rooms.
func _furnish(info: Dictionary, seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var choose := func(role: String) -> String:
		var pool := _props(role)
		return pool[dice.randi() % pool.size()]
	var type: String = info["type"]
	var size := Room.SIZE
	# A great spirit furnishes its own hall.
	if type in ["mystic", "oracle"]:
		return
	if type in ["fight", "start"]:
		var broken: Dictionary = info.get("broken", {})
		# What breaks is kept together, a store in one corner and not a pot here and there.
		var corners := [Vector2(44, 58), Vector2(size.x - 60, 58), Vector2(44, size.y - 62), Vector2(size.x - 60, size.y - 62)].filter(func(at: Vector2) -> bool:
			var pile := Rect2(at - Vector2(12, 14), Vector2(40, 40))
			return not _room.decor.any(func(item: Array) -> bool: return pile.has_point(item[1])) and not _room.ponds.any(func(pond: Rect2) -> bool: return pond.intersects(pile)))
		var corner: Vector2 = corners[dice.randi() % corners.size()] if not corners.is_empty() else Vector2(44, 58)
		for i in dice.randi_range(2, 4):
			var where := corner + Vector2((i % 2) * 15, (i / 2) * 12)
			var sprite: String = choose.call("break")
			if not broken.has(i):
				loot.breakables.append([_sprite(sprite, where), i])
	if type == "fight":
		_add_hazards(info, dice)
	if type == "start":
		# A light by the door and the spirit of the floor's first room.
		_sprite(biome["torch"], Vector2(size.x / 2, 8))
		lights.lamp(Vector2(size.x / 2, 20), 52.0, lights.flame(), 0.34)
		_sprite(choose.call("start"), size / 2 + Vector2(-64, -40))
		if stage == 2 or floor_number > 1:
			_sprite(choose.call("stairs") if stage == 2 else "pr-stairs-up", size / 2 + Vector2(64, -40))
	elif COMPOSED.has(type):
		_compose(type)
	elif type in ["mini", "boss"] and info.get("plan", "") == "open":
		# Old remains on the bare floor of an arena.
		for spot: Array in [["pr-rubble", Vector2(104, 84)], ["pr-bones", Vector2(376, 84)], ["pr-bones", Vector2(104, 212)], ["pr-rubble", Vector2(376, 212)]]:
			var rest := _sprite(spot[0], spot[1])
			rest.modulate = BACKDROP
			rest.z_index = -1
	if info.get("shrine", "") != "":
		_add_shrine(info["shrine"])


## The things of a special room, each in its own place round the middle.
func _compose(type: String) -> void:
	var middle := Room.SIZE / 2
	for piece: Array in COMPOSED[type]:
		var where: Vector2 = middle + piece[1]
		var node := _sprite(piece[0], where)
		if SHINING.any(func(word: String) -> bool: return word in piece[0]):
			lights.lamp(where, 52.0, lights.flame(), 0.34)
		else:
			# A chest of the scenery must not pass for one that opens.
			node.modulate = BACKDROP
	lights.lamp(middle + Vector2(0, -8), 72.0, lights.flame(), 0.22)


## A short message at the bottom of the screen.
## A short buzz for something worth it, if the player wants it; not twice on top of itself.
func buzz(milliseconds: int) -> void:
	var now := Time.get_ticks_msec()
	if not Meta.setting("haptics") or now < _buzz_free:
		return
	_buzz_free = now + milliseconds + 90
	Input.vibrate_handheld(milliseconds)


## A legendary thing gets a beam, a held breath and a fanfare.
func herald(where: Vector2) -> void:
	var beam := Beam.new()
	beam.position = where
	_world.add_child(beam)
	Sound.play("achievement")
	Sound.play("magic")
	feel.stop(0.35)
	feel.shake(0.2, 2.0)
	screen_fx.flash("fx-flash-level")
	buzz(120)


func toast(text: String) -> void:
	_hud.toast(text)


func _add_feature(sprite: String) -> void:
	_feature = _sprite(sprite, _room.free_near(Room.SIZE / 2))


## A piece of scenery: turned down, unless it is something that glows.
func _scenery(id: String, where: Vector2) -> void:
	var node := _sprite(id, where)
	if SHINING.any(func(word: String) -> bool: return word in id):
		lights.lamp(where, 40.0, lights.flame(), 0.26)
	else:
		node.modulate = BACKDROP


func _add_portal() -> void:
	_portal_wait = 1.2
	_portal_armed = false
	var sprite := "portal" if biome["id"] == "dungeon" else "pr-portal-%d" % (1 + floor_number % 4)
	if stage == 2:
		var step_id: String = biome["id"] + "-stairs"
		var stairs := _sprite("shared-stairs" if biome["id"] == "dungeon" else step_id, _dry(Room.SIZE / 2 + Vector2(-40, -44)))
		stairs.z_index = -1
		stairs.scale = Vector2(2, 2)
	_portal = _sprite("room-exit-%d" % (1 + floor_number % 3) if stage == 2 else sprite, _dry(Room.SIZE / 2 + Vector2(0, -48)))
	# The way on is the biggest thing in the room and says what it is.
	var side: float = SpriteLibrary.entry("room-exit-1" if stage == 2 else sprite)["width"]
	_portal.scale = Vector2.ONE * 48.0 / side
	lights.lamp(_portal.position, 70.0, Color("7fe9ff"), 0.4)
	var pulse := _portal.create_tween().set_loops()
	pulse.tween_property(_portal, "scale", Vector2.ONE * 54.0 / side, 0.6)
	pulse.tween_property(_portal, "scale", Vector2.ONE * 48.0 / side, 0.6)
	var name_tag := Label.new()
	name_tag.text = "NEXT FLOOR" if stage == 2 else "EXIT"
	name_tag.add_theme_font_size_override("font_size", 8)
	name_tag.add_theme_color_override("font_outline_color", Color("0b0816"))
	name_tag.add_theme_constant_override("outline_size", 3)
	name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_tag.size = Vector2(80, 12)
	name_tag.position = _portal.position + Vector2(-40, 22)
	name_tag.z_index = 20
	_world.add_child(name_tag)


# --- what the action button reaches ---

func fighting() -> bool:
	return _waves_left > 0 or not _enemies.is_empty()


## A spot near the point that the hero can walk to.
func _dry(point: Vector2) -> Vector2:
	for offset: Vector2 in [Vector2.ZERO, Vector2(0, 32), Vector2(48, 0), Vector2(-48, 0), Vector2(0, -32), Vector2(64, 32), Vector2(-64, 32)]:
		var spot: Vector2 = _room.free_near(point + offset)
		if not _room.ponds.any(func(pond: Rect2) -> bool: return pond.grow(10).has_point(spot)):
			return spot
	return _room.free_near(point)


## Everything here that can still be used, in reach or not.
func _usable() -> Array:
	var info: Dictionary = cells[at]
	var options: Array = []
	if _stall:
		options.append_array(_stall.options())
	elif _feature and not info["used"] and not (info["type"] == "altar" and _shrine_curse() == ""):
		var word: String = {"chest": "OPEN", "smith": "FORGE", "captive": "TALK", "altar": "READ"}.get(info["type"], "USE")
		var option := {"kind": "feature", "word": word, "at": _feature.position}
		# The great spirits need no sign.
		if not info["type"] in ["mystic", "oracle"]:
			option["node"] = _feature
		options.append(option)
	for entry: Array in _chests:
		options.append({"kind": "chest", "word": "UNLOCK" if entry.size() > 2 else "OPEN", "at": entry[0].position, "entry": entry, "node": entry[0],
			"shut": entry.size() > 2 and keys <= 0})
	if _shrine:
		options.append({"kind": "shrine", "word": "READ" if _shrine_kind == "curse" else "USE", "at": _shrine.position, "node": _shrine})
	if pact.spot() != null:
		options.append({"kind": "contract", "word": "BET", "at": pact.spot()})
	return options


## Picks the closest usable thing; nothing can be used while the fight is on.
func _update_focus() -> void:
	_focus = {}
	var calm := not fighting()
	var options := _usable()
	if _hero.is_alive() and not _done and calm:
		var best := REACH
		var arm := loot.near_arm()
		var near := options.duplicate()
		if not arm.is_empty():
			near.append({"kind": "arm", "word": "TAKE", "at": arm[0].position, "entry": arm})
		for option: Dictionary in near:
			var distance: float = _hero.position.distance_to(option["at"])
			if distance < best:
				best = distance
				_focus = option
	_light_up(options, calm)
	if _stall:
		_stall.choose(_focus.get("slot", -1))
	_controls.set_action(_focus.get("word", ""))
	_prompt.visible = not _focus.is_empty()
	if not _focus.is_empty():
		_prompt.text = _focus.get("say", _focus["word"])
		_prompt.modulate = Color("ff8a94") if _focus.get("poor", false) else Color.WHITE
		_prompt.position = _focus.get("over", _focus["at"] + Vector2(0, -18)) + Vector2(-_prompt.size.x / 2.0, -12)


## Lights up what can be used, and puts out what no longer can.
func _light_up(options: Array, calm: bool) -> void:
	var lit := {}
	# What no key is at hand for cannot be opened, and so it is not pointed at.
	_shut.clear()
	for option: Dictionary in options:
		if option.has("node"):
			lit[option["node"]] = option["at"]
			if option.get("shut", false):
				_shut.append(option["node"])
	if _lever and not cells[at].get("disarmed", false):
		lit[_lever] = _lever.position
	for node: Variant in _marked:
		if is_instance_valid(node) and not lit.has(node):
			Beacon.strip(node)
	_marked = lit.keys()
	for node: Node2D in lit:
		var mark := Beacon.dress(node, Beacon.GOLD, _focus.get("node") != node)
		# The lever works in a fight too.
		mark.calm = (calm and not _room.locked and not node in _shut) or node == _lever


## Things to use that are off the screen, for the arrows at its edge.
func marked() -> Array:
	# While the fight is on nothing opens, so nothing is pointed at.
	if fighting() or _room.locked:
		return []
	return _marked.filter(func(node: Variant) -> bool: return is_instance_valid(node) and node.is_inside_tree() and node != _lever and not node in _shut)


## What the card at the foot of the screen shows: the ware or the weapon the hero stands at.
func inspected() -> Dictionary:
	if _focus.get("kind", "") == "ware":
		return _stall.ware(_focus["slot"])
	var arm := loot.near_arm()
	return {"id": arm[1]} if not arm.is_empty() else {}


## The action button: opens, talks or takes whatever is in reach.
func use() -> void:
	if _focus.is_empty() or fighting():
		return
	var focus := _focus
	_focus = {}
	var info: Dictionary = cells[at]
	match focus["kind"]:
		"ware":
			_stall.buy(focus["slot"])
		"restock":
			_stall.restock()
		"feature":
			_controls.release()
			if _npc:
				_npc.play(&"act")
			if info["type"] == "chest":
				_open_room_chest()
			elif info["type"] == "altar":
				# The altar no longer gives for free: it offers a curse to whoever wants one.
				Sound.play("menu")
				interact.emit("CurseOffer")
			else:
				Sound.play("menu")
				interact.emit(SCREENS[info["type"]])
		"chest":
			_open_small_chest(focus["entry"])
		"shrine":
			if _shrine_kind == "curse":
				if _shrine_curse() != "":
					_controls.release()
					interact.emit("CurseOffer")
			else:
				_use_shrine(info)
		"contract":
			if _tutorial:
				_tutorial.read_pact()
			_controls.release()
			interact.emit("Bets")
		"arm":
			loot.take_arm(focus["entry"])


func _open_small_chest(entry: Array) -> void:
	if finds.unlock(entry):
		return
	var chest: AnimatedSprite2D = entry[0]
	if finds.bites(cells[at], chest):
		_chests.erase(entry)
		return
	Meta.count("chests")
	feedback("fb-sparkle")
	_chests.erase(entry)
	cells[at]["small_chest_open"] = true
	Sound.play("chest")
	chest.sprite_frames = SpriteLibrary.animations({"idle": "it-chest-%s-open" % entry[1]}, ["idle"])
	chest.play(&"idle")
	if random.randf() < 0.2 and spare_arm():
		loot.drop_weapon(loot.roll_weapon(floor_number, _hero.weapons), chest.position + Vector2(24, -18))
	for i in 3:
		loot.drop(loot.pick(["coin"] if i == 0 else ["food"] if i == 1 else ["orb", "scroll"]), chest.position + Vector2(20, 0))


## Chests give one weapon a floor at most; the floor boss's is on top of it.
func spare_arm() -> bool:
	if arm_floor == floor_number:
		return false
	arm_floor = floor_number
	return true


## What the chest at the end of a fight holds.
func _fill_reward(type: String) -> Dictionary:
	var reward := {"coins": spoils["coins"], "items": spoils["items"].duplicate(), "weapon": ""}
	if type == "fight":
		reward["items"].append("it-orb-blue")
		if random.randf() < 0.2:
			reward["items"].append(loot.pick(["food", "potion"]))
		if random.randf() < FIGHT_ARM and spare_arm():
			reward["weapon"] = loot.roll_weapon(floor_number, _hero.weapons)
	else:
		reward["items"].append_array([loot.pick(["gem"]), loot.pick(["gem"]), loot.pick(["key"]), loot.pick(["scroll"]),
			loot.roll_passive(floor_number), "it-orb-blue", "it-orb-blue", "it-orb-blue"])
		if type == "boss" or (random.randf() < 0.25 and spare_arm()):
			reward["weapon"] = loot.roll_weapon(floor_number, _hero.weapons, "epic" if type == "boss" else "rare")
	if type == "fight":
		finds.promise(cells[at], reward)
		trials.reward(reward)
	reward["spot"] = _dry(Room.SIZE / 2 + Vector2(0, 8))
	return reward


func _place_reward(spot: Vector2) -> void:
	_reward = _sprite(chest_sprite(false), spot)
	_reward.stop()
	_reward.frame = 0
	_reward_wait = 0.6
	effect("fx-poof", spot + Vector2(0, -8))


## The reward needs no button: the room is clear, so a touch opens it.
func _step_reward(delta: float) -> void:
	if not _reward:
		return
	_reward_wait -= delta
	if _reward_wait > 0 or _hero.position.distance_to(_reward.position) > 20:
		return
	var reward: Dictionary = cells[at]["reward"]
	cells[at].erase("reward")
	var where := _reward.position
	_reward.queue_free()
	_reward = null
	_opened(_sprite(chest_sprite(true), where), true)
	Meta.count("chests")
	Sound.play("chest")
	feedback("fb-sparkle")
	for i in 3:
		if reward["coins"] >= 1:
			loot.drop("it-coin-gold", where, reward["coins"] / 3.0 / Loot.COIN_SHARE)
	for id: String in reward["items"]:
		loot.drop(id, where)
	if reward["weapon"] != "":
		loot.drop_weapon(reward["weapon"], where + Vector2(0, 24))
	loot.pull_all()


## The chest of a treasure room: a weapon and an item fall out. A key opens
## the richer lock.
func _open_room_chest() -> void:
	var tier := floor_number
	if keys > 0:
		keys -= 1
		tier += 1
	var where := _feature.position
	Meta.count("chests")
	Sound.play("chest")
	feedback("fb-sparkle")
	use_feature()
	if spare_arm():
		loot.drop_weapon(loot.roll_weapon(tier, _hero.weapons), where + Vector2(-26, 22))
	else:
		loot.drop(loot.roll_passive(floor_number), where + Vector2(-26, 22))
	loot.drop(loot.roll_passive(tier), where + Vector2(26, 22))


## An opening chest plays once and stays open.
func _opened(node: AnimatedSprite2D, now: bool) -> void:
	node.sprite_frames.set_animation_loop(&"idle", false)
	node.stop()
	if now:
		node.play(&"idle")
	else:
		node.frame = node.sprite_frames.get_frame_count(&"idle") - 1


func _sprite(id: String, position_in_room: Vector2) -> AnimatedSprite2D:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": id})
	node.position = position_in_room
	node.offset = Vector2(0, -float(SpriteLibrary.entry(id)["height"]) / 3)
	node.play(&"idle")
	_world.add_child(node)
	return node


# --- frame ---

const STATIC_DAMAGE := 20.0
const EMBER_DAMAGE := 5.0
const EMBER_STEP := 22.0
const THORNS_DAMAGE := 20.0
const THORNS_REACH := 56.0
const RETURN_DAMAGE := 25.0
const RETURN_SPEED := 240.0


func _static_dash() -> void:
	if not boons.has("static") or not _hero.dashing():
		_shocked.clear()
		return
	for enemy: Node2D in _enemies.duplicate():
		if not _shocked.has(enemy) and enemy.is_awake() and _hero.position.distance_to(enemy.position) < enemy.radius + 14:
			_shocked.append(enemy)
			combat.strike(enemy, STATIC_DAMAGE * _hero.strength() * damage_bonus, Vector2.ZERO, "", 0.0, "storm", false, false)
			effect("fx-emp", enemy.position + Vector2(0, -enemy.chest))

## Whoever hurt the hero pays for it, and so does everyone as close. It waits for the next
## frame, so that no foe dies in the middle of its own blow.
func _thorns() -> void:
	if not _thorns_due:
		return
	_thorns_due = false
	effect("fx-shockwave", _hero.position)
	for enemy: Node2D in _enemies.duplicate():
		if enemy.is_awake() and _hero.position.distance_to(enemy.position) <= THORNS_REACH + enemy.radius:
			combat.strike(enemy, THORNS_DAMAGE * _hero.strength() * damage_bonus, _hero.position.direction_to(enemy.position), "", 0.0, "", false, false)


## A dash with the trail leaves small fires behind it.
func _ember_trail() -> void:
	if not boons.has("ember") or not _hero.dashing():
		_ember_at = Vector2.INF
		return
	if _hero.position.distance_to(_ember_at) < EMBER_STEP:
		return
	_ember_at = _hero.position
	combat.add_zone(_ember_at, 12.0, EMBER_DAMAGE * _hero.strength() * damage_bonus, "burn", 1.0, 1.5,
		"fx-st-burn", "fire")


func _physics_process(delta: float) -> void:
	if not _done and _farewell == null:
		_time += delta
		_watch(delta)
	_fit_camera()
	if _farewell:
		_update_hud()
		_step_farewell(delta)
		return
	if _leaving.is_valid():
		_step_leaving(delta)
		return
	var still := feel.stopped(delta)
	feel.camera(delta, _camera, _hero, _controls.move_vector() != Vector2.ZERO)
	if still:
		return
	if finale and finale.step(delta):
		_update_hud()
		return
	if _training:
		_step_training(delta)
	if _tutorial:
		_tutorial.step(delta)
		# Time runs backwards: nothing else moves.
		if _tutorial.rewinding:
			_update_hud()
			return
	if _hero.step(delta, _controls.move_vector(), _enemies, _controls.attacking(delta)):
		if _hero.energy >= _hero.weapon["energy"] * _hero.energy_scale:
			_strike()
		else:
			_hero.shove()
			combat.shove(_hero, SHOVE_DAMAGE * _hero.strength() * damage_bonus)
	_ability_buffer -= delta
	if _ability_buffer > 0 and _hero.ability_wait <= 0:
		use_ability()
	_static_dash()
	_ember_trail()
	_thorns()
	combat.step(delta)
	cover.step(delta)
	var view := get_viewport_rect().size / _camera.zoom
	var screen := Rect2(_camera.get_screen_center_position() - view / 2, view).grow(-4)
	# After a perfect dodge everyone but the hero is slow for a moment.
	var lesson_pace: float = _tutorial.pace if _tutorial else 1.0
	var foe_delta := delta * (SLOWMO_PACE if _slowmo > 0 else 1.0) * lesson_pace
	_slowmo -= delta
	_part_crowd()
	for enemy in _enemies.duplicate():
		enemy.seen = screen.has_point(enemy.position + Vector2(0, -enemy.chest))
		# A frozen foe still appears, it only does nothing afterwards.
		if not (cheat_frozen and enemy.is_awake()):
			enemy.step(foe_delta, _hero)
	_step_slams()
	_step_falls()
	_step_medics(foe_delta)
	_step_tells(foe_delta)
	# Shots leave from chest height: against the top wall they start above the floor.
	for shot in _shots.duplicate():
		var flying: bool = shot.step(delta, _enemies, _room.inner().grow(10), combat.on_hit)
		# The floor point under the shot decides what it runs into.
		if shot.bounces > 0 and not shot.back_to and shot.life > 0:
			flying = shot.bounce(_room, delta) or flying
		if flying and not shot.back_to and _room.blocked(shot.position + Vector2(0, 4)):
			cover.hit(shot.position + Vector2(0, 4), shot.damage, shot.velocity)
			if shot.blast > 0:
				combat.on_hit(shot, null)
			flying = false
		if not flying:
			_shots.erase(shot)
			if shot.impact_sprite() != "":
				effect(shot.impact_sprite(), shot.position)
			shot.queue_free()
	for shot in _enemy_shots.duplicate():
		var coming: bool = shot.step_hostile(foe_delta, _hero, _room.inner().grow(10))
		if coming and _room.blocked(shot.position + Vector2(0, 4)):
			cover.hit(shot.position + Vector2(0, 4), shot.damage, shot.velocity)
			coming = false
		if not coming:
			_enemy_shots.erase(shot)
			if shot.impact_sprite() != "":
				effect(shot.impact_sprite(), shot.position)
			shot.queue_free()
	_remove_dead()
	loot.step(delta)
	if _hero.is_alive():
		_step_room_objects(delta)
	_update_door()
	_atmosphere(delta)
	_score()
	if _hero.is_alive() and not _done:
		_step_room(delta)
		if not _tutorial:
			_step_hints(delta)
	_update_hud()


func _step_room(delta: float) -> void:
	var info: Dictionary = cells[at]
	trials.step(delta)
	event.step(delta)
	pact.step()
	# The lessons say for themselves when a room is done.
	if _tutorial:
		pass
	elif mode == "arena":
		arena.step(delta)
	elif _enemies.is_empty() and _waves_left > 0:
		_next_wave -= delta
		if _next_wave <= 0:
			_spawn_wave()
	elif finale:
		pass
	elif _enemies.is_empty() and _room.locked and _farewell == null:
		# A boss has its scene before the room counts as cleared.
		_on_cleared(info)
	_step_reward(delta)
	_update_focus()
	if _portal:
		_portal_wait -= delta
		var gap := _hero.position.distance_to(_portal.position)
		_portal_armed = _portal_armed or (_portal_wait <= 0 and gap > 20)
		if _portal_armed and gap < 18:
			# The way off a floor goes through the choice of a power.
			if stage == 2 and _boon_floor != floor_number and any_power():
				_portal_armed = false
				_portal_wait = 0.5
				_controls.release()
				interact.emit("Boon")
			else:
				# A new floor arrives with a transition of its own.
				_leave(_next_stage, ["fx-tr-iris", "fx-tr-dissolve", "fx-tr-diag", "fx-tr-bars", "fx-tr-glitch", "fx-tr-spiral"][(floor_number + 1) % 6] if stage == 2 else "fx-tr-iris")
			return
	if not _room.locked:
		for direction: Vector2i in _room.doors:
			var past := (_hero.position - Room.entrance(direction)).dot(Vector2(direction))
			if past > 13 and absf((_hero.position - Room.SIZE / 2).dot(Vector2(direction.y, direction.x))) < 18:
				if mode == "training":
					_leave(func() -> void: pause_requested.emit(), "fx-tr-iris")
				else:
					_leave(_enter.bind(at + direction, -direction), "fx-tr-iris")
				return


## Goes on to another room once the screen has closed.
func _leave(way: Callable, sprite: String) -> void:
	_leaving = way
	_leaving_left = WIPE_OUT
	_leaving_wipe = sprite
	screen_fx.wipe(sprite, true, WIPE_OUT)


func _step_leaving(delta: float) -> void:
	_leaving_left -= delta
	if _leaving_left > 0:
		return
	var way := _leaving
	_leaving = Callable()
	screen_fx.wipe(_leaving_wipe, false, WIPE_IN)
	way.call()


func _on_cleared(info: Dictionary) -> void:
	_hud.banner("ui-hud-clear")
	info["cleared"] = true
	essence += Altar.room_essence(info["type"], difficulty + Altar.LAP_LEVELS * lap)
	_room.set_locked(false)
	if rooted:
		_hero.heal(_hero.max_hp * 0.12, "tree")
	if _hero.ability["passive"] == "grace":
		_hero.heal(_hero.max_hp * 0.08)
	for shot in _enemy_shots:
		shot.queue_free()
	_enemy_shots.clear()
	_map.keys = keys
	_map.show_map(cells, at)
	# The spoils of a boss stay on the floor for the hero to walk over.
	var last: bool = info["type"] == "boss" and floor_number == FLOORS and mode != "endless" and not leads_to_heart()
	trials.finish()
	event.stop()
	if info["type"] == "boss":
		pact.judge()
	if not last and info["type"] in ["fight", "mini", "boss"]:
		info["reward"] = _fill_reward(info["type"])
		_place_reward(info["reward"]["spot"])
	if info["type"] == "fight":
		loot.pull_all()
		Sound.play("quest")
		var roll := random.randf()
		if roll < 0.26:
			info["shrine"] = "heal" if roll < 0.06 else "curse" if roll < 0.2 else "gamble"
			_add_shrine(info["shrine"])
	if not last:
		checkpoint()
	if last:
		coins += spoils["coins"]
		loot.collect_all()
		_done = true
		_controls.release()
		# The last boss has its say before the run is over.
		var after := create_tween()
		after.tween_interval(1.7)
		after.tween_callback(finished.emit.bind(true))
	elif info["type"] in ["mini", "boss"]:
		_find_blueprint(info["type"])
		_hero.heal(_hero.max_hp * (0.25 if info["type"] == "boss" else 0.12))
		screen_fx.flash("fx-flash-heal")
		Sound.play("rockfall")
		_add_portal()


## Bosses leave plans of weapons; they are kept even if the run is lost.
func _find_blueprint(type: String) -> void:
	if type == "mini" and random.randf() > 0.35:
		return
	var id := Forge.find(Forge.blueprint_rarity(floor_number, random.randf()), random)
	if id != "":
		toast("Blueprint: " + String(Data.weapons[id]["name"]))


## The floor as counted from the entrance, rounds and all.
func floor_shown() -> int:
	return lap * FLOORS + floor_number


## Whether there is still a power to offer.
func any_power() -> bool:
	return Boons.ALL.keys().any(func(id: String) -> bool:
		return not (id in boons or id in banished) and Unlocks.boon_open(id))


## Past the last floor of a true run the guard waits. The runs of a day and of a week end before him.
func leads_to_heart() -> bool:
	return stage == 2 and floor_number == FLOORS and mode == ""


## What the guard is worth.
func heart_essence() -> int:
	return Altar.room_essence("boss", difficulty) * 2


## The guard is gone, and the run is won.
func finish_heart() -> void:
	bosses_slain += 1
	kills += 1
	xp += 80
	essence += heart_essence()
	cells[at]["cleared"] = true
	coins += spoils["coins"]
	_done = true
	_controls.release()
	finished.emit(true)


func leave_floor() -> void:
	_boon_floor = floor_number
	_next_stage()


func _next_stage() -> void:
	_controls.release()
	# Coins of a chest left shut are not lost.
	if cells[at].has("reward"):
		coins += cells[at]["reward"]["coins"] * loot.thrift()
	# The rooms of the last stage are gone with what lies in them.
	loot.arms.clear()
	Sound.play("portal")
	effect("fx-teleport", _hero.position)
	if stage == 1:
		stage = 2
	elif leads_to_heart():
		stage = 3
		SpriteLibrary.forget()
	else:
		stage = 1
		floor_number += 1
		if mode == "endless" and floor_number > FLOORS:
			floor_number = 1
			lap += 1
			toast("Round %d: everything grows stronger" % (lap + 1))
		# The sheets of the floor behind, its great boss among them, are let go of.
		SpriteLibrary.forget()
	_new_stage()


## The freed one says thanks in their own way and is gone.
func farewell_captive() -> void:
	var free := _npc
	if not free:
		return
	_npc = null
	_feature = null
	free.play(&"act")
	var going := free.create_tween()
	going.tween_interval(1.1)
	going.tween_callback(func() -> void: effect("fx-teleport", free.position + Vector2(0, -12)))
	going.tween_property(free, "modulate:a", 0.0, 0.35)
	going.tween_callback(free.queue_free)


func _remove_dead() -> void:
	for enemy in _enemies.duplicate():
		# Parts fall with their boss.
		if enemy is Part and (enemy.hp <= 0 or not is_instance_valid(enemy.boss) or enemy.boss.hp <= 0):
			_break_part(enemy)
		elif enemy is Part:
			continue
		elif enemy.hp <= 0:
			kills += 1
			_combo_left = COMBO_TIME
			combo += 1
			_reward_combo()
			best_combo = maxi(best_combo, combo)
			Meta.best("best_combo", best_combo)
			Meta.count("kills")
			Meta.discover("enemies", enemy.id)
			var with: String = _hero.weapon["template"]
			if not mode in ["training", "tutorial"] and Mastery.credit(with):
				toast("%s mastered: every %dth attack strikes harder" % [Mastery.KINDS[with][0], Mastery.EVERY])
				Sound.play("achievement")
			if enemy.is_boss or enemy.elite != "":
				buzz(90 if enemy.is_boss else 35)
			if enemy.is_boss:
				bosses_slain += 1
				var kind := "bosses" if cells[at]["type"] == "boss" else "minis"
				Meta.count(kind)
				if kind == "bosses" and _hero.taken <= _boss_taken:
					Meta.count("flawless")
				if kind == "bosses" and enemy == _boss and not mode in ["training", "tutorial"]:
					_last_words(enemy)
			_hero.energy = minf(_hero.energy + 1, _hero.max_energy)
			xp += enemy.cost * 2
			# A mini-boss bursts; an ordinary foe is seen falling.
			if enemy.is_boss:
				effect("fx-poof", enemy.position + Vector2(0, -enemy.chest))
				effect("fx-death", enemy.position + Vector2(0, -enemy.chest))
			var farewell: String = Skins.FAREWELLS.get(Skins.outfit(hero_id), "")
			effect(farewell if farewell != "" and not enemy.is_boss else "fx-wisp", enemy.position + Vector2(0, -enemy.chest - 8))
			effect("fx-smoke", enemy.position)
			if enemy.is_boss:
				effect("fx-sparks", enemy.position)
			Sound.play({"dec-body-slime": "slime", "dec-body-bones": "skeleton", "dec-body-ghost": "ghost", "dec-body-humanoid": "zombie",
				"dec-body-beast": "bat"}.get(enemy.remains, "kill"))
			_drop_remains(enemy)
			if enemy.is_boss:
				_sweep()
			loot.drop_from_enemy(enemy)
			if enemy.has_meta(&"mimic"):
				finds.spit(enemy.position)
			if enemy == _boss:
				_last_boss = enemy.id
				_boss = null
				_clear_tells()
				for trap: Node2D in traps:
					trap.off = true
			if enemy.elite == "blast":
				add_tell({"kind": "circle", "position": enemy.position, "radius": 44.0, "fill": 0.8, "damage": enemy.damage * 1.5})
				effect("fx-elite-fuse", enemy.position).scale = Vector2.ONE * 2.0
			_enemies.erase(enemy)
			enemy.queue_free()


## The camera goes to the beaten boss; the shard leaves it and it is again who it was, says what
## it has to, turns to light, and is gone.
func _last_words(boss: Node2D) -> void:
	var story := Freed.story(boss.id, hero_id)
	var heard: Array = SaveGame.data.get("heard", [])
	_farewell_talk = Freed.talk(boss.id, hero_id, story in heard)
	if not story in heard:
		SaveGame.data["heard"] = heard + [story]
	var stand: String = Boss.sheets(boss.id, boss.phase)["idle"]
	_farewell = AnimatedSprite2D.new()
	_farewell.sprite_frames = SpriteLibrary.animations({"stand": stand, "change": boss._boss["death"],
		"peace": "boss-%s-peace-idle" % boss.id}, ["change"])
	_farewell.position = boss.position + Vector2(0, boss.ground)
	_farewell.flip_h = boss._sprite.flip_h
	_farewell.play(&"stand")
	_world.add_child(_farewell)
	_controls.release()
	for shot: Node2D in _enemy_shots + _shots:
		shot.queue_free()
	_enemy_shots.clear()
	_shots.clear()
	# What it had called falls with it.
	for other: Node2D in _enemies:
		if other != boss and not other is Part:
			other.hp = 0
			other.create_tween().tween_property(other, "modulate:a", 0.0, 0.5)
	_farewell_falls = false
	_farewell_changes = true
	_camera.reparent(_world)
	_farewell_scene = _farewell.create_tween()
	_farewell_scene.tween_property(_camera, "global_position", _farewell.position + Vector2(0, -20), 0.6).set_trans(Tween.TRANS_SINE)
	_farewell_scene.tween_callback(_change_back)
	_farewell_shown = 0.0
	_farewell_calm = 0.0
	_farewell_lines = 0
	_farewell_settled = false


## The pack draws how each boss turns back into itself; its last frame is the first of its rest.
func _change_back() -> void:
	Sound.play("bossfree")
	feel.shake(0.25, 2.5)
	_farewell.play(&"change")
	_farewell.animation_finished.connect(_speak, CONNECT_ONE_SHOT)
	_farewell_scene = _farewell.create_tween()
	_farewell_scene.tween_property(_camera, "global_position", _farewell_face(), 1.6).set_trans(Tween.TRANS_SINE)


## Where the view rests while a freed boss speaks: it is far smaller than it was, and stands above the words.
func _farewell_face() -> Vector2:
	return _farewell.position + SpriteLibrary.body("boss-%s-peace-idle" % _last_boss).get_center() + Vector2(0, 14)


func _speak() -> void:
	if not _farewell_changes:
		return
	_farewell_changes = false
	_farewell_scene.kill()
	_camera.global_position = _farewell_face()
	_farewell.play(&"peace")
	_hud.say(_farewell_talk)
	_farewell_shown = 0.0
	_farewell_lines = _farewell_talk.size()


func _step_farewell(delta: float) -> void:
	_farewell_shown += delta
	_farewell_calm += delta
	if _farewell_calm >= QUIET:
		_farewell_settled = true
	if _farewell_changes:
		return
	if _farewell_lines != _hud.lines_left():
		# The next line came by itself, and is new to the eye too.
		_farewell_lines = _hud.lines_left()
		_farewell_shown = 0.0
	if not _farewell_falls and not _hud.talking() and _farewell_shown > 0.6:
		_fall()


## The words may be turned: the player has stopped hitting, and the line has been up for a moment.
func can_hurry() -> bool:
	return _farewell != null and _farewell_settled and _farewell_shown >= LINE_LEAST


func _fall() -> void:
	_farewell_scene.kill()
	_farewell_falls = true
	_farewell_shown = 0.0
	Sound.play("bosslight")
	_farewell.pause()
	var picture := _farewell.sprite_frames.get_frame_texture(&"peace", _farewell.frame)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://game/dissolve.gdshader")
	paint.set_shader_parameter("gone", 0.0)
	if picture is HiTexture:
		var tall: float = picture.sheet.get_height()
		paint.set_shader_parameter("body", Vector2(picture.source.position.y, picture.source.end.y) / tall)
	_farewell.material = paint
	_farewell_scene = _farewell.create_tween()
	_farewell_scene.tween_property(paint, "shader_parameter/gone", 1.0, FALL_TIME)
	_farewell_scene.tween_interval(0.25)
	_farewell_scene.tween_callback(_end_farewell)


func _end_farewell() -> void:
	_farewell_scene.kill()
	_camera.reparent(_hero)
	# The view glides back from where it was.
	feel.lead_from(_camera.position)
	_farewell.queue_free()
	_farewell = null
	if not turned:
		turned = true
		_hero.turn()


## A tap shows the whole line, another turns it, and after the last one cuts the fall. Taps left over from the fight do nothing.
func _input(event: InputEvent) -> void:
	if finale and event is InputEventScreenTouch and event.pressed and (finale.tap(event.position) or finale.hides_hud and _hud.finish()):
		get_viewport().set_input_as_handled()
		return
	if _farewell == null or not (event is InputEventScreenTouch or event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	var meant := can_hurry()
	_farewell_calm = 0.0
	if not meant:
		return
	_farewell_shown = 0.0
	if not _farewell_changes and _hud.finish():
		return
	if _farewell_changes:
		_speak()
	elif _farewell_falls:
		_end_farewell()
	else:
		_hud.next_line()
		if not _hud.talking():
			_fall()


func _settle_farewell() -> void:
	if _farewell == null:
		return
	_hud.say([])
	_end_farewell()
	_remove_dead()
	if _enemies.is_empty() and _room.locked:
		_on_cleared(cells[at])


## Clears the floor of what a fight left on it: remains, puddles, warnings.
func _sweep() -> void:
	for mark: Node in _floor_layer.get_children():
		if mark.has_meta(&"remains"):
			var fade := mark.create_tween()
			fade.tween_property(mark, "modulate:a", 0.0, 0.6)
			fade.tween_callback(mark.queue_free)
	_clear_tells()


# --- what combat needs from the run ---

func hero() -> Node2D:
	return _hero


## True once the run is won and only the last words are being said.
func is_over() -> bool:
	return _done


func enemies() -> Array:
	return _enemies


## Enemy shots around a point vanish.
func erase_hostile(at: Vector2, reach: float) -> void:
	for shot: Node2D in _enemy_shots.duplicate():
		if shot.position.distance_to(at) <= reach:
			_enemy_shots.erase(shot)
			shot.queue_free()


func add_shot(shot: Node2D) -> void:
	_shots.append(shot)
	_world.add_child(shot)


## A looping picture that stays until its owner frees it.
## Destroys enemy shots inside the arc of a swing.
## Knocks enemy shots down in a slice, at most "limit" of them (-1 is no limit); returns how many.
func parry(at: Vector2, aim: Vector2, reach: float, half: float, limit := -1) -> int:
	var chest := at + Vector2(0, -6)
	var cut := 0
	for shot: Node2D in _enemy_shots.duplicate():
		if cut == limit:
			break
		var offset: Vector2 = shot.position - chest
		if offset.length() <= reach and (offset.length() < 10 or absf(aim.angle_to(offset)) <= half):
			_enemy_shots.erase(shot)
			effect("dec-fx-spark", shot.position)
			Sound.play("clang")
			if boons.has("return"):
				_send_back(shot)
			shot.queue_free()
			cut += 1
	return cut


## A cut shot comes back as the hero's own, at the closest foe.
func _send_back(from: Node2D) -> void:
	var way: Vector2 = -from.velocity.normalized()
	var best := INF
	for enemy: Node2D in _enemies:
		var offset: Vector2 = enemy.position + Vector2(0, -enemy.chest) - from.position
		if enemy.is_awake() and offset.length() < best:
			best = offset.length()
			way = offset.normalized()
	var shot := Projectile.new()
	shot.setup(from.picture, way, RETURN_SPEED, RETURN_DAMAGE * _hero.strength() * damage_bonus)
	shot.position = from.position
	add_shot(shot)


## The ground an ability strikes, shown at its true reach and felt: the fight holds for
## a moment, the camera jolts and the hero swells into the blow.
func impact(where: Vector2, radius: float, color: Color, extra := {}, weight := 1.0) -> void:
	var node := Impact.new()
	node.position = where
	node.radius = radius
	node.color = color
	for key: String in extra:
		node.set(key, extra[key])
	_world.add_child(node)
	if weight <= 0:
		return
	feel.stop(0.09 * weight)
	feel.shake(0.3 * weight, 4.5 * weight)
	buzz(int(45 * weight))
	if lights:
		lights.flash(where, color)
	_hero.scale = Vector2.ONE * (1.0 + 0.35 * weight)
	_hero.create_tween().tween_property(_hero, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)


## Where the room's things stand, for pictures that live on their own.
func world() -> Node:
	return _world


func marker(sprite: String, where: Vector2) -> AnimatedSprite2D:
	return _sprite(sprite, where)


## A short straight flash for beams and lightning.
func flash_line(from: Vector2, to: Vector2, element := "") -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.width = 8
	if not _beam:
		_beam = SpriteLibrary.loose("fx-beam-seg")
	line.texture = _beam
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	Reactions.paint(line, "fx-beam-seg", element)
	_world.add_child(line)
	line.create_tween().tween_property(line, "modulate:a", 0.0, 0.12).finished.connect(line.queue_free)


func swap_weapon() -> void:
	if finale and finale.jump():
		return
	if not _hero.switch_weapon() or _done:
		return
	pact.swapped()
	if _hero.take_opening():
		_strike()


## One paid attack of the weapon in the hands.
func _strike() -> void:
	_hero.pay_shot()
	combat.fire(_hero, _hero.strength() * damage_bonus * (1.0 + 0.15 * weapon_level) * _hero.weapon["damage"])


func use_ability() -> void:
	if finale and finale.jump():
		return
	if _done:
		return
	if _hero.cast():
		_ability_buffer = 0.0
		pact.used_ability()
		combat.ability(_hero, _hero.strength() * damage_bonus)
	elif _hero.ability_wait > 0 and _hero.ability_wait <= Hero.BUFFER:
		# Pressed a moment before the ability is back: it goes off then.
		_ability_buffer = Hero.BUFFER


func _add_enemy_shot(sprite: String, from: Vector2, direction: Vector2, speed: float, damage: float, status: String, by := "") -> void:
	speed *= Difficulty.shot_speed(difficulty) * (1.25 if rule("hail") else 1.0)
	var shot := Projectile.new()
	shot.setup(sprite, direction, speed, damage)
	shot.position = from
	shot.life = 6.0
	shot.status = status
	shot.by = by
	_enemy_shots.append(shot)
	_world.add_child(shot)


func _add_enemy(enemy: CharacterBody2D) -> void:
	enemy.room = _room
	enemy.may_attack = may_attack
	# A bound argument follows those of the signal.
	enemy.shoot.connect(_add_enemy_shot.bind(enemy.called()))
	enemy.summon.connect(_summon)
	if cheat_foe_health != 1.0:
		enemy.hp *= cheat_foe_health
		enemy.full_hp = enemy.hp
		if enemy.is_boss:
			enemy.max_hp *= cheat_foe_health
	_enemies.append(enemy)
	_world.add_child(enemy)


## The others wait their turn: the fight stays readable.
func may_attack(enemy: Node2D) -> bool:
	var count := 0
	for other: Node2D in _enemies:
		if other != enemy and other.group() == enemy.group() and other.busy():
			count += 1
	return count < ATTACKERS + Difficulty.attackers(difficulty)


## A boss attack that rises from the ground: it shows first and bites a moment later.
func _on_slam(sprite: String, where: Vector2, reach: float) -> void:
	# A wide blow is a ring of spikes, so that what will hurt is what is seen.
	var places: Array = [where]
	if reach > 20:
		places = range(10).map(func(i: int) -> Vector2: return where + Vector2.from_angle(TAU * i / 10.0) * (reach - 10.0))
	for place: Vector2 in places:
		effect(sprite, place + Vector2(0, -8))
	Sound.play("rockfall")
	get_tree().create_timer(0.45, false).timeout.connect(func() -> void:
		if is_instance_valid(_hero) and _hero.position.distance_to(where) < reach:
			_hero.hurt(20, _boss.called() if is_instance_valid(_boss) else ""))


## Waves that run together share their safe places.
func _havens() -> Array[Vector2]:
	var within := 0.0
	for other: Node2D in _tells:
		if other.kind == "wave":
			return other.havens
		if other.kind == "shrink":
			within = other.inner
	return Telegraph.roll_havens(random, within)


func add_tell(shape: Dictionary) -> void:
	var warning := Telegraph.new()
	for key: String in shape:
		warning.set(key, shape[key])
	warning.z_index = -1
	if warning.kind == "wave":
		warning.havens = _havens()
	if is_instance_valid(_boss):
		warning.by = _boss.called()
	if warning.kind == "dark":
		warning.z_index = 5
	elif warning.kind == "prop":
		warning.z_index = 0
	elif warning.kind == "cover":
		# A block never comes down on anyone.
		var spot: Vector2 = warning.position
		if not _room.inner().has_point(spot) or _room.blocked(spot) or spot.distance_to(_hero.position) < 30 \
				or _enemies.any(func(enemy: Node2D) -> bool: return spot.distance_to(enemy.position) < enemy.radius + 16):
			warning.free()
			return
		warning.position = (Vector2(_cell_of(spot)) + Vector2(0.5, 0.5)) * Room.TILE
		warning.z_index = 0
		_room.block(_cell_of(spot))
	_world.add_child(warning)
	_tells.append(warning)


## A foe shoved into a hole is gone; an elite claws its way out, hurt.
func _step_falls() -> void:
	for enemy: Node2D in _enemies:
		var spot: Vector2 = enemy.fell
		if spot == Vector2.INF:
			continue
		enemy.fell = Vector2.INF
		if enemy.hp <= 0:
			continue
		effect("fx-expl-16" if _room.molten else "fx-dust", spot)
		effect("fx-smoke2", spot)
		Sound.play("lava" if _room.molten else "rockfall")
		feel.shake(0.12, 2.0)
		if enemy.elite != "":
			var blow: float = enemy.full_hp * PIT_SHARE
			enemy.hit(blow, Vector2.ZERO)
			if Meta.setting("numbers"):
				number(enemy.position + Vector2(0, -enemy.top), blow, false)
			continue
		_sink(enemy, spot)
		# Nothing is left of it on the floor, and its loot lands at the edge.
		enemy.remains = ""
		enemy.shield = 0.0
		enemy.hit(enemy.full_hp * 10, Vector2.ZERO)


## The last sight of it, shrinking away into the hole.
func _sink(enemy: Node2D, where: Vector2) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = enemy.picture()
	ghost.flip_h = enemy._sprite.flip_h
	ghost.position = where + enemy._sprite.position
	_world.add_child(ghost)
	var tween := ghost.create_tween().set_parallel()
	tween.tween_property(ghost, "scale", Vector2.ZERO, 0.4)
	tween.tween_property(ghost, "position:y", where.y + 4, 0.4)
	tween.tween_property(ghost, "modulate", Color(1.0, 0.4, 0.1, 0.4) if _room.molten else Color(0, 0, 0, 0.4), 0.4)
	tween.chain().tween_callback(ghost.queue_free)


## Foes thrown into walls, crates and barrels pay for it.
func _step_slams() -> void:
	for enemy: Node2D in _enemies:
		var spot: Vector2 = enemy.slammed
		if spot == Vector2.INF:
			continue
		enemy.slammed = Vector2.INF
		if enemy.hp <= 0:
			continue
		var blow: float = enemy.full_hp * SLAM_SHARE
		cover.hit(spot, blow)
		enemy.hit(blow, Vector2.ZERO)
		effect("fx-smoke2", spot)
		effect("dec-fx-spark", spot)
		Sound.play("hit")
		feel.shake(0.12, 2.0)
		if Meta.setting("numbers"):
			number(enemy.position + Vector2(0, -enemy.top), blow, false)


func _on_perfect() -> void:
	_slowmo = SLOWMO_TIME
	Sound.play("block")
	effect("fx-shockwave", _hero.position)
	toast("Perfect dodge")


func _reward_combo() -> void:
	if combo % COMBO_STEP != 0:
		return
	match (combo / COMBO_STEP - 1) % 3:
		0:
			coins += 2
			toast("Combo x%d: +2 coins" % combo)
		1:
			_hero.energy = minf(_hero.energy + 20, _hero.max_energy)
			toast("Combo x%d: +20 energy" % combo)
		2:
			_hero.rush_left = 5.0
			toast("Combo x%d: speed up" % combo)
	Sound.play("buy")


## An elite medic mends everyone near it, so it is the one to kill first.
func _step_medics(delta: float) -> void:
	for medic: Node2D in _enemies:
		if medic.elite != "medic" or not medic.is_awake() or medic.hp <= 0:
			continue
		medic.mend_wait -= delta
		if medic.mend_wait > 0:
			continue
		medic.mend_wait = 2.0
		for other: Node2D in _enemies:
			if other != medic and not other.is_boss and other.hp > 0 and other.hp < other.full_hp \
					and other.position.distance_to(medic.position) < 80:
				other.hp = minf(other.hp + other.full_hp * 0.12, other.full_hp)
				effect("fx-st-regen", other.position + Vector2(0, -other.top - 4))
				# The thread shows who is doing the mending.
				var span: Vector2 = other.position - medic.position
				var thread := effect("fx-elite-heal-link", medic.position + span / 2 + Vector2(0, -8))
				thread.rotation = span.angle()
				thread.scale.x = span.length() / 16.0


func _step_tells(delta: float) -> void:
	for warning: Node2D in _tells.duplicate():
		if warning.step(delta, _hero):
			continue
		if warning.struck and warning.style != "":
			Strikes.show(self, warning)
			feel.shake(0.14, 2.5)
			Sound.play("rockfall")
		elif warning.struck:
			effect("fx-expl-32", warning.position)
			effect("fx-smoke2", warning.position)
			feel.shake(0.1, 2.0)
			Sound.play("rockfall")
		_drop_tell(warning)
		# Some cover bursts when its time is up.
		if warning.kind == "cover" and warning.harm > 0:
			add_tell({"kind": "circle", "position": warning.position, "radius": 36.0, "fill": 0.6, "damage": warning.harm})


func _clear_tells() -> void:
	for warning: Node2D in _tells.duplicate():
		_drop_tell(warning)


func _drop_tell(warning: Node2D) -> void:
	if warning.kind == "cover":
		_room.unblock(_cell_of(warning.position))
	_tells.erase(warning)
	warning.queue_free()


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / Room.TILE).floor())


## Between the phases of a boss the air clears, and the room turns against the hero.
func _on_phase(boss: Node2D, phase: int) -> void:
	_clear_tells()
	for shot: Node2D in _enemy_shots:
		shot.queue_free()
	_enemy_shots.clear()
	effect("fx-shockwave", boss.position)
	feel.shake(0.3, 3.0)
	# Its parts rise from the second phase, and once more late in the longest fights.
	if phase in [2, 4] and boss.parts == 0 and Part.SPECS.has(boss.id):
		_raise_parts(boss)
	# The ent has no arena of its own: spikes grow in it.
	if phase >= 2 and traps.is_empty() and boss._boss["id"] == "ent":
		_raise_traps(boss)


func _raise_parts(boss: Node2D) -> void:
	var spec: Dictionary = Part.SPECS[boss.id]
	for i in int(spec["count"]):
		var part := Part.new()
		_add_enemy(part)
		part.tell.connect(add_tell)
		part.rise(boss, i)
		boss.parts += 1
	toast("Break the %ss: they shield it" % spec["name"])


## A broken part is no kill of its own: it frees some energy and weakens the armour.
func _break_part(part: CharacterBody2D) -> void:
	effect("fx-death", part.position + Vector2(0, -8))
	effect("fx-smoke", part.position)
	Sound.play("block")
	_enemies.erase(part)
	part.queue_free()
	if _boss and _boss.hp > 0:
		_boss.parts -= 1
		# Two orbs: a part takes a fair share of the energy bar to break.
		for side: float in [-8.0, 8.0]:
			loot.drop("it-orb-blue", part.position + Vector2(side, 0))
		if _boss.parts == 0:
			toast("The armour is broken!")


## A few traps of the biome come up in the arena, clear of where the two now stand.
func _raise_traps(boss: Node2D) -> void:
	var pool: Array
	pool = ["trap-spikes"]
	var slots := TRAP_SLOTS.filter(func(where: Vector2) -> bool:
		return where.distance_to(_hero.position) > 60 and where.distance_to(boss.position) > 40 and not _room.blocked(where))
	for i in mini(4, slots.size()):
		if pool.is_empty():
			return
		var where: Vector2 = slots.pop_at(random.randi() % slots.size())
		var trap := Trap.new()
		trap.setup(self, pool[random.randi() % pool.size()], where, randf() * 3)
		trap.z_index = -1
		traps.append(trap)
		_world.add_child(trap)
		effect("fx-smoke2", where)


func _on_roar(boss: Node2D) -> void:
	effect("boss-fx-roar", boss.position + Vector2(0, -boss.top))
	effect("boss-fx-embers", boss.position + Vector2(0, -boss.chest))
	var aura := AnimatedSprite2D.new()
	aura.sprite_frames = SpriteLibrary.animations({"idle": "boss-fx-aura"})
	aura.show_behind_parent = true
	boss.add_child(aura)
	aura.play(&"idle")


## Leaves the body (or the boss's death animation) on the floor.
func _drop_remains(enemy: Node2D) -> void:
	if enemy.is_boss:
		# A floor boss falls in its own scene; the others fall where they stand.
		if _farewell == null and enemy._boss["death"] != "":
			_topple(enemy, enemy._boss["death"], enemy.ground)
	elif enemy.remains != "":
		_topple(enemy, Enemy.fall(enemy.id), Enemy.lift(enemy.id, enemy._sprite.scale.y))
		var spill: String = {"dec-body-slime": "slime", "dec-body-plant": "poison", "dec-body-fungus": "acid", "dec-body-demon": "blood",
			"dec-body-beast": "blood", "dec-body-ash": "lava", "dec-body-robot": "oil", "dec-body-crystal": "ice", "dec-body-ghost": "arcane",
			"dec-body-shell": "water"}.get(enemy.remains, "")
		if spill != "" and random.randf() < 0.5:
			_lay("dec-pud-" + spill, enemy.position + Vector2(2, 3))
			if spill == "water":
				_room.water.append(Rect2(enemy.position - Vector2(4, 2), Vector2(12, 10)))
		var debris: String = {"dec-body-bones": "bone", "dec-body-crystal": "crystal", "dec-body-robot": "metal", "dec-body-shell": "stone"}.get(enemy.remains, "")
		if debris != "":
			_lay("dec-deb-" + debris, enemy.position + Vector2(-5, 2))
		if enemy.status.active.has("bleed"):
			_lay("dec-st-claw", enemy.position)
		elif enemy.status.active.has("shock"):
			_lay("dec-st-ring", enemy.position)
		elif enemy.status.active.has("stun"):
			_lay("dec-st-crater", enemy.position)
		elif enemy.status.active.has("slow"):
			_lay("dec-st-trail", enemy.position)
		elif enemy.status.active.has("poison"):
			_lay("dec-st-rune", enemy.position)
		elif random.randf() < 0.3:
			_lay("dec-st-foot", enemy.position + Vector2(8, 0))
		loot.mote(["dec-xp-s", "dec-xp-m", "dec-xp-l"][0 if enemy.cost <= 2 else 1 if enemy.cost <= 4 else 2], enemy.position + Vector2(6, -2))
		if enemy.status.active.has("freeze"):
			_lay("dec-st-frost", enemy.position)
		elif enemy.status.active.has("burn"):
			_lay("dec-st-scorch", enemy.position)


## The body falls where it stood and stays on the floor, darker than the living.
func _topple(enemy: Node2D, sprite: String, height: float) -> void:
	var body := effect(sprite, enemy.position)
	body.animation_finished.disconnect(body.queue_free)
	# Drawn from its place on the floor, so that the living pass in front of it.
	body.offset.y = enemy._sprite.position.y / enemy._sprite.scale.y
	body.scale = enemy._sprite.scale
	body.flip_h = enemy._sprite.flip_h
	body.set_meta(&"remains", true)
	var falling := body.create_tween()
	falling.tween_property(body, "offset:y", height / body.scale.y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	body.animation_finished.connect(func() -> void:
		body.reparent(_floor_layer)
		body.create_tween().tween_property(body, "modulate", Color(0.55, 0.55, 0.62), 0.8))


## A still picture on the floor: the last frame of the sprite.
func _lay(sprite: String, where: Vector2) -> void:
	if sprite == "":
		return
	var picture := Sprite2D.new()
	picture.texture = SpriteLibrary.frame(sprite, int(SpriteLibrary.entry(sprite)["frames"]) - 1)
	picture.position = where
	picture.set_meta(&"remains", true)
	_floor_layer.add_child(picture)


## Summoned helpers are capped so a slow fight cannot snowball.
func _summon(id: String, where: Vector2) -> void:
	if _enemies.size() >= 14:
		return
	var row: Dictionary = Data.floors[str(floor_number)]
	var enemy := Enemy.new()
	enemy.setup(id, row["hp"] * _toughness(), row["dmg"] * Difficulty.damage(difficulty))
	enemy.position = _room.free_near(where.clamp(_room.inner().position + Vector2(8, 8), _room.inner().end - Vector2(8, 8)))
	_add_enemy(enemy)


## Each wave spends half of the floor's budget on random enemies.
func _spawn_wave() -> void:
	_waves_left -= 1
	_next_wave = 0.8
	var row: Dictionary = Data.floors[str(floor_number)]
	var budget := int(row["budget"] * Difficulty.budget(difficulty) * (1.35 if rule("swarm") else 1.0)) / WAVES
	var harder := 1.0
	if mode == "arena":
		budget = int(budget * Arena.crowd(arena.wave()))
		harder = Arena.hardness(arena.wave())
	elif mode == "endless":
		budget = int(budget * Endless.crowd(lap))
		harder = Endless.hardness(lap)
	var area := _room.inner().grow(-12)
	var elite_due: bool = random.randf() < ELITE_CHANCE[0 if floor_number == 1 else 1]
	# A room that promised danger keeps its word in every wave.
	elite_due = elite_due or cells[at].get("prize", "") == "risk"
	while budget > 0:
		# Only enemies of this floor that the rest of the budget can pay for.
		var pool: Array = Data.enemies.keys().filter(func(id: String) -> bool:
			return Data.enemies[id]["biome"] == biome["id"] and Data.enemies[id]["cost"] <= budget)
		if pool.is_empty():
			break
		var enemy := Enemy.new()
		enemy.setup(pool[random.randi() % pool.size()], row["hp"] * _toughness() * harder, row["dmg"] * Difficulty.damage(difficulty) * harder)
		budget -= enemy.cost
		if elite_due:
			elite_due = false
			enemy.make_elite(Enemy.TRAITS.keys()[random.randi() % Enemy.TRAITS.size()])
		enemy.position = _free_point(area)
		_add_enemy(enemy)


func _free_point(area: Rect2) -> Vector2:
	var point := Vector2.ZERO
	for attempt in 20:
		point = area.position + Vector2(random.randf(), random.randf()) * area.size
		var dry := not _room.ponds.any(func(pond: Rect2) -> bool: return pond.grow(6).has_point(point))
		if dry and not _room.blocked(point) and point.distance_to(_hero.position) >= 80:
			break
	return _room.free_near(point)


func _boss_choices(type: String) -> Array:
	var kind := "mini" if type == "mini" else "boss"
	return Data.bosses.keys().filter(func(id: String) -> bool:
		return Data.bosses[id]["biome"] == biome["id"] and Data.bosses[id]["kind"] == kind)


## Foes make room for each other: bodies are wider than the feet that hold them apart.
const ELBOW := 34.0

func _part_crowd() -> void:
	for i in _enemies.size():
		var one: Node2D = _enemies[i]
		if one.is_boss or one is Part or not one.is_awake():
			continue
		for n in range(i + 1, _enemies.size()):
			var other: Node2D = _enemies[n]
			if other.is_boss or other is Part or not other.is_awake():
				continue
			var gap: Vector2 = other.position - one.position
			# Rows overlap less than files do: a body is taller than its shadow.
			var room: float = one.girth + other.girth
			var near := Vector2(gap.x, gap.y * 1.4).length()
			if near >= room:
				continue
			var way := gap.normalized() if gap.length() > 0.5 else Vector2.from_angle(i * 2.4)
			var push := way * ELBOW * (1.0 - near / room)
			one.spread -= push
			other.spread += push


## The sheets of everyone who lives on this floor load in the background.
func _warm_foes() -> void:
	for id: String in Data.enemies:
		if Data.enemies[id]["biome"] == biome["id"]:
			SpriteLibrary.warm(Enemy.strips(id).values() + [Enemy.fall(id)])


## The boss that waits on this floor, chosen once and loaded in the background.
func _ready_boss(type: String) -> String:
	var key := [floor_number, stage, lap, type]
	if not _boss_picks.has(key):
		var choices := _boss_choices(type)
		_boss_picks[key] = choices[random.randi() % choices.size()]
		SpriteLibrary.warm(Boss.sheets(_boss_picks[key], 1).values())
		if type == "mini":
			SpriteLibrary.warm([Data.bosses[_boss_picks[key]]["death"]])
	return _boss_picks[key]


## "pick" names the boss; empty takes one of the biome.
func _spawn_boss(type: String, pick := "") -> void:
	var row: Dictionary = Data.floors[str(floor_number)]
	_boss = Boss.new()
	var choices := _boss_choices(type)
	var harder := Arena.hardness(arena.wave()) if mode == "arena" else Endless.hardness(lap) if mode == "endless" else 1.0
	_boss.setup_boss(pick if pick != "" else choices[random.randi() % choices.size()], row["boss_hp" if type == "boss" else "miniboss_hp"] * _toughness() * harder,
		row["dmg"] * Difficulty.damage(difficulty) * harder)
	_boss.deepen(floor_number - 1 + (mini(lap, 3) if mode == "endless" else 0) + mini(difficulty, 2))
	_boss.rage_at = 1.1 if rule("fury") else 0.6 if mode == "endless" else Difficulty.rage_at(difficulty)
	_boss.roared.connect(_on_roar)
	_boss.slam.connect(_on_slam)
	var look := Strikes.style_of(_boss._boss["id"])
	_boss.tell.connect(func(shape: Dictionary) -> void: add_tell(_boss.hastened(shape.merged({"style": look}))))
	_boss.phased.connect(_on_phase)
	_boss.crowd = func() -> int: return _enemies.size() - 1 - _boss.parts if _boss else 0
	# Energy shaken out of the boss: it falls towards the hero, so that a fight never runs dry.
	_boss.shed.connect(func(from: Node2D) -> void:
		var way := Vector2.from_angle(random.randf() * TAU) * 18.0
		loot.drop("it-orb-blue", from.position.lerp(_hero.position, 0.45) + way))
	_boss.position = Room.SIZE / 2 + Vector2(0, -40)
	if _boss.position.distance_to(_hero.position) < 90:
		_boss.position = Room.SIZE - _hero.position
	_boss.position = _room.free_near(_boss.position)
	if _boss._boss["kind"] == "boss":
		SpriteLibrary.warm(Boss.sheets(_boss.id, 2).values())
	_add_enemy(_boss)


func effect(sprite: String, where: Vector2) -> AnimatedSprite2D:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": sprite}, ["idle"])
	node.position = where
	node.animation_finished.connect(node.queue_free)
	if lights and BURSTING.any(func(word: String) -> bool: return word in sprite):
		lights.flash(where, _burst_colour(sprite))
	_world.add_child(node)
	node.play(&"idle")
	return node


func _burst_colour(sprite: String) -> Color:
	for element: String in Reactions.ELEMENT_COLORS:
		if element in sprite:
			return Reactions.ELEMENT_COLORS[element]
	return Color("ffb45a")


# --- HUD ---

func _build_hud() -> void:
	add_child(_layer)
	_layer.add_child(_weather)
	_layer.add_child(screen_fx)
	_hud.run = self
	_layer.add_child(_hud)
	# What has been picked up stands in rows under the weapons, clear of them.
	_bag.position = Vector2(10 + Edge.inset(get_viewport()), 106)
	_bag.columns = BAG_COLUMNS
	_bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag.add_theme_constant_override("h_separation", 1)
	_bag.add_theme_constant_override("v_separation", 1)
	_layer.add_child(_bag)
	_buffs.position = Vector2(180 + Edge.inset(get_viewport()), 10)
	_buffs.add_theme_constant_override("separation", 1)
	_layer.add_child(_buffs)
	_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map.position = Vector2(-5 - Edge.inset(get_viewport()), 38)
	_layer.add_child(_map)
	_controls.dodge_pressed.connect(func() -> void:
		if finale and finale.jump():
			return
		_hero.dodge(_controls.move_vector())
		effect("dec-fx-dash", _hero.position))
	_controls.ability_pressed.connect(use_ability)
	_layer.add_child(_controls)
	_controls.swap_pressed.connect(swap_weapon)
	_controls.action_pressed.connect(func() -> void:
		if not (finale and finale.jump()):
			use())
	_hud.pause_pressed.connect(func() -> void: pause_requested.emit())


## Which things matter right now, for the hints of a new player.
func _step_hints(delta: float) -> void:
	# A hint waits, unseen and unspent, while something else is being said.
	if _hud.busy():
		return
	var due := ["move"]
	var cost: float = _hero.price(_hero.weapons[_hero.slot]) * _hero.energy_scale
	if fighting() and not _enemies.is_empty():
		due.append("attack")
		if _hero.energy < cost:
			due.append("energy")
		if _enemies.size() >= 3 and _hero.ability_wait <= 0 and _hero.energy >= _hero.ability["cost"]:
			due.append("ability")
	if _hero.taken > 0:
		due.append("dash")
	if not _focus.is_empty():
		due.append("action")
	if _hero.weapons[1] != "":
		due.append("swap")
	if is_instance_valid(_boss):
		due.append("boss")
	if essence > 0 and not fighting():
		due.append("essence")
	hints.step(delta, due)


func _update_hud() -> void:
	var cost: float = _hero.price(_hero.weapons[_hero.slot]) * _hero.energy_scale
	_controls.set_weapon(SpriteLibrary.icon(_hero.weapon["id"]), cost, _hero.weapon["kind"] == "melee", _hero.energy >= cost)
	_controls.set_ability(_hero.ability["name"], _hero.ability_wait, _hero.energy >= _hero.ability["cost"])
	if _bag_size != _hero.items.size():
		_fill_bag()
	_update_buffs()



## One icon for each kind of thing carried, with a count on those held more than once.
func _fill_bag() -> void:
	_bag_size = _hero.items.size()
	for child in _bag.get_children():
		child.queue_free()
	var counts := {}
	for id: String in _hero.items:
		counts[id] = counts.get(id, 0) + 1
	for id: String in counts:
		var icon := TextureRect.new()
		icon.texture = SpriteLibrary.frame(id)
		icon.custom_minimum_size = Vector2(11, 11)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if counts[id] > 1:
			var many := Label.new()
			many.text = str(counts[id])
			many.add_theme_font_size_override("font_size", 6)
			many.add_theme_constant_override("outline_size", 3)
			many.add_theme_color_override("font_outline_color", Color("0b0816"))
			many.position = Vector2(6, 3)
			icon.add_child(many)
		_bag.add_child(icon)


## Icons for what currently helps or hinders the hero, and for the boss's ailments.
func _update_buffs() -> void:
	var icons: Array[String] = []
	var from_items := {"armor": "armor", "regen": "regen", "damage": "strength", "crit": "crit", "greed": "lucky", "lifesteal": "vampire",
		"speed": "haste", "rate": "time", "block": "shield", "hp": "bless"}
	for id: String in _hero.items:
		var effect_name: String = Data.items[id]["effect"]
		if from_items.has(effect_name) and not icons.has("icon-st-" + from_items[effect_name]):
			icons.append("icon-st-" + from_items[effect_name])
	if _hero.hp < _hero.max_hp * 0.3:
		icons.append("icon-st-rage")
	if not favours.is_empty():
		icons.append("icon-st-reflect")
	if _boss:
		for status: String in _boss.status.active:
			icons.append(SpriteLibrary.status_icon(status))
	var key := ",".join(icons)
	if key == _buff_key:
		return
	_buff_key = key
	for child in _buffs.get_children():
		child.queue_free()
	for id in icons:
		var picture := TextureRect.new()
		picture.texture = SpriteLibrary.frame(id)
		picture.custom_minimum_size = Vector2(12, 12)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_buffs.add_child(picture)


## Centres the room on screens wider than it.
func _fit_camera() -> void:
	var view := get_viewport_rect().size / _camera.zoom
	var spare := Vector2(maxf(view.x - Room.SIZE.x, 0), maxf(view.y - Room.SIZE.y, 0)) / 2
	spare += OVERSCROLL
	_camera.limit_left = int(-spare.x)
	_camera.limit_top = int(-spare.y)
	_camera.limit_right = int(Room.SIZE.x + spare.x)
	_camera.limit_bottom = int(Room.SIZE.y + spare.y)


# --- outside control ---

## Freezes the run while a menu screen is on top of it.
func set_active(active: bool) -> void:
	_controls.release()
	_layer.visible = active
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


## Combo timer, carried item, new weapons and the shake of a hit taken.
func _watch(delta: float) -> void:
	_combo_left -= delta
	if _combo_left <= 0:
		combo = 0
	# A rare outfit wakes as the kills follow one another.
	_hero.glow = clampf(combo / GLOW_AT, 0.0, 1.0)
	if _hero.weapon["id"] != _last_weapon:
		_last_weapon = _hero.weapon["id"]
		Meta.discover("weapons", _last_weapon)
	match carried:
		"potion":
			if _hero.hp > 0 and _hero.hp < _hero.max_hp * 0.25:
				_use_carried("Health potion")
				_hero.heal(_hero.max_hp * 0.4)
				Sound.play("potion")
				Meta.count("potions")
		"energy":
			if _hero.energy < 10:
				_use_carried("Energy potion")
				_hero.energy = _hero.max_energy
				Sound.play("potion")
				Meta.count("potions")
		"bomb":
			if _boss and _boss.is_awake():
				_use_carried("Bomb")
				Sound.play("explosion")
				screen_fx.flash("fx-flash-white")
				combat.strike(_boss, _boss.hp * 0.15, Vector2.ZERO, "", 0.0, "", false, false)
		"scroll":
			_use_carried("Map scroll")
			loot.apply(_map_scroll())
	if _hero.taken > _last_taken:
		_last_taken = _hero.taken
		feel.shake(0.25, 2.0)


func _use_carried(title: String) -> void:
	carried = ""
	toast(title + " used")


func _map_scroll() -> String:
	for id: String in Data.items:
		if Data.items[id]["effect"] == "map":
			return id
	return ""


## A damage number floating up from an enemy.
func number(where: Vector2, amount: float, critical: bool) -> void:
	var label := Label.new()
	label.text = str(maxi(1, roundi(amount)))
	label.add_theme_font_size_override("font_size", 10 if critical else 8)
	label.add_theme_color_override("font_color", Color("ffe45e") if critical else Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color("0b0816"))
	label.add_theme_constant_override("outline_size", 3)
	label.position = where + Vector2(-6, -8)
	label.z_index = 20
	_world.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 14, 0.5)
	tween.tween_callback(label.queue_free)


## A short word rising over an enemy: the name of a reaction.
func word(where: Vector2, text: String, color: Color) -> void:
	number(where, 1, true)
	var label: Label = _world.get_child(-1)
	label.text = text
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", color)
	label.position.x = where.x - text.length() * 2.5


## The coins just taken, rising in gold.
func gain(where: Vector2, amount: float) -> void:
	number(where, amount, true)
	var label: Label = _world.get_child(-1)
	label.text = "+" + label.text
	label.add_theme_font_size_override("font_size", 8)


func boss() -> Node:
	return _boss


## Health given back by source, in whole points.
func healed_whole() -> Dictionary:
	var whole := {}
	for from: String in _hero.healed:
		if _hero.healed[from] >= 1.0:
			whole[from] = int(_hero.healed[from])
	return whole


func stats() -> Dictionary:
	return {"run_id": run_id, "seconds": int(_time), "dealt": int(dealt), "taken": int(_hero.taken), "bosses": bosses_slain, "wave": arena_done,
		"best_combo": best_combo, "floor": "wave %d" % (arena_done + 1) if mode == "arena" else "%d-%d" % [floor_shown(), stage],
		"reached": floor_shown() * 10 + stage, "depth": 0 if mode in ["rush", "arena", "endless"] else floor_number * 10 + stage, "mode": mode, "week": week, "day": day, "kills": kills,
		"run_coins": int(coins), "essence": essence - pact.debt(contract, bet, essence), "xp": xp, "time": "%02d:%02d" % [int(_time) / 60, int(_time) % 60],
		# For the journal: who played and where the run stopped.
		"hero": hero_id, "room": cells[at]["type"] if cells.has(at) else "", "boons": boons.duplicate(), "weapon": _hero.weapon["id"],
		"boss": _boss.id if is_instance_valid(_boss) else "", "blame": _hero.last_blow,
		"items": Array(_hero.items), "curses": Array(curses), "max_hp": int(_hero.max_hp), "armor": int(_hero.armor),
		"healed": healed_whole(), "trained": trained, "burnt": finale != null and finale.burning}


func revive() -> void:
	_done = false
	screen_fx.flash("fx-flash-level")
	_hero.revive()
	if finale:
		finale.revived()


## Marks the special room of this cell as spent.
func use_feature() -> void:
	cells[at]["used"] = true
	if cells[at]["type"] == "chest" and _feature:
		var position_in_room := _feature.position
		_feature.queue_free()
		_feature = _sprite(chest_sprite(true), position_in_room)
		_opened(_feature, true)


func skip_stage() -> void:
	loot.collect_all()
	if stage == 3 or floor_number == FLOORS and stage == 2 and mode != "endless" and not leads_to_heart():
		_done = true
		finished.emit(true)
	else:
		_next_stage()


func _on_died() -> void:
	_done = true
	_controls.release()
	if finale:
		finale.died()
		if finale.burning:
			# The first meeting: no wind and no phoenix brings anyone back from it.
			var end := stats()
			end["won"] = false
			RunSave.write({"result": end, "difficulty": difficulty})
			await get_tree().create_timer(2.6, false).timeout
			finished.emit(false)
			return
	# Written at once: closing the app during the animation must not undo a death.
	var wind := not winded and Altar.total("wind") > 0
	if not second_life and not wind:
		var result := stats()
		result["won"] = false
		RunSave.write({"result": result, "difficulty": difficulty})
	# Lets the death animation play before the screen changes.
	await get_tree().create_timer(1.0, false).timeout
	if wind:
		winded = true
		_done = false
		_hero.revive()
		if finale:
			finale.revived()
		_hero.hp = _hero.max_hp * Altar.total("wind")
		effect("hero-nova", _hero.position)
		screen_fx.flash("fx-flash-level")
		toast("Second wind")
		return
	if second_life:
		second_life = false
		_done = false
		_hero.revive()
		_hero.hp = _hero.max_hp
		if finale:
			finale.revived()
		damage_bonus *= 1.5
		for enemy in _enemies:
			if enemy.is_awake() and enemy.hp > 0:
				combat.strike(enemy, 150.0 + 100.0 * floor_number, Vector2.ZERO, "burn", 1.0, "fire", false, false)
		effect("hero-nova", _hero.position)
		screen_fx.flash("fx-flash-level")
		toast("The phoenix gives you a second life")
		return
	finished.emit(false)
