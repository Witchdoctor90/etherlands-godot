extends RefCounted
## Bets on oneself. A bookie waits in the first room of every floor and offers three; one
## is held at a time. A bet won multiplies the essence earned while it stood, and a bet
## lost takes away as much essence as winning it would have added.

const Hud := preload("res://game/hud.gd")

## id -> name, what it asks, multiplier, what is watched, its limit, floors ahead.
## A damage limit grows with the harm of the floor it is judged on.
const ALL := {
	"quick": {"name": "QUICK FLOOR", "goal": "Floor boss down within 6 min", "mult": 1.5, "watch": "time", "limit": 360.0, "ahead": 0},
	"clean": {"name": "THIN SKIN", "goal": "Take under %d damage this floor", "mult": 1.6, "watch": "taken", "limit": 45.0, "ahead": 0},
	"duel": {"name": "SHORT DUEL", "goal": "Floor boss down in 40 s", "mult": 1.4, "watch": "boss_time", "limit": 40.0, "ahead": 0},
	"untouched": {"name": "UNTOUCHED", "goal": "Under %d damage in the boss fight", "mult": 1.8, "watch": "boss_taken", "limit": 15.0, "ahead": 0},
	"bare": {"name": "BARE HANDS", "goal": "No ability until the boss falls", "mult": 1.5, "watch": "ability", "limit": 0.0, "ahead": 0},
	"loyal": {"name": "ONE WEAPON", "goal": "No weapon swap until the boss falls", "mult": 1.3, "watch": "swap", "limit": 0.0, "ahead": 0},
	"frail": {"name": "GLASS BONES", "goal": "Max HP -25% until the boss falls", "mult": 1.6, "watch": "frail", "limit": 0.0, "ahead": 0},
	"road": {"name": "LONG ROAD", "goal": "Boss two floors on within 18 min", "mult": 2.0, "watch": "time", "limit": 1080.0, "ahead": 2},
	"iron": {"name": "IRON RUN", "goal": "Under %d damage for three floors", "mult": 2.5, "watch": "taken", "limit": 110.0, "ahead": 2},
}
const OFFERS := 3
const FRAIL_SHARE := 0.75
const ICONS := {"time": "ic-trial-timer", "boss_time": "ic-trial-timer", "taken": "ic-trial-nohit", "boss_taken": "ic-trial-nohit",
	"ability": "ic-door-risk", "swap": "ic-door-weapon", "frail": "ic-door-health"}

var run: Node
var _sign: Node2D
var _tag: Label


func active() -> bool:
	return run.contract in ALL and not run.bet.is_empty()


static func goal(id: String, limit: float) -> String:
	var text: String = ALL[id]["goal"]
	return text % int(limit) if "%d" in text else text


## The limit of a bet made now.
func limit_of(id: String) -> float:
	var row: Dictionary = ALL[id]
	if row["watch"] in ["taken", "boss_taken"]:
		var floor_then := mini(run.floor_number + int(row["ahead"]), 5)
		return roundf(row["limit"] * float(Data.floors[str(floor_then)]["dmg"]))
	return row["limit"]


func words(id: String) -> String:
	return "Bet x%.1f: %s" % [ALL[id]["mult"], goal(id, run.bet.get("limit", limit_of(id)))]


## What a lost bet still owes: the same share of the essence earned since it was made
## as a won one adds to it. Settled at the boss, or when the run ends before that.
static func debt(contract: String, bet: Dictionary, essence: int) -> int:
	if not contract in ALL or not bet.get("lost", false):
		return 0
	return mini(essence, _stake(contract, bet, essence))


static func _stake(contract: String, bet: Dictionary, essence: int) -> int:
	return int(round((ALL[contract]["mult"] - 1.0) * maxf(essence - bet["essence"], 0)))


## The bookie in the first room of a floor.
func begin(info: Dictionary) -> void:
	_sign = null
	if info["type"] != "start" or run.stage != 1 or run.mode == "rush" or active():
		return
	_sign = run._sprite("npc-bookie-idle", run._room.SIZE / 2 + Vector2(0, -44))
	_tag = Label.new()
	_tag.text = "BETS"
	_tag.add_theme_font_size_override("font_size", 8)
	_tag.add_theme_color_override("font_color", Color("ffe45e"))
	_tag.add_theme_color_override("font_outline_color", Color("0b0816"))
	_tag.add_theme_constant_override("outline_size", 3)
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.size = Vector2(64, 12)
	_tag.position = _sign.position + Vector2(-32, -46)
	_tag.z_index = 20
	run._world.add_child(_tag)


## Three bets of this floor; the long ones only where there are floors enough ahead.
func offers() -> Array:
	var pool: Array = ALL.keys().filter(func(id: String) -> bool: return run.floor_number + int(ALL[id]["ahead"]) <= 5)
	var picker := RandomNumberGenerator.new()
	picker.seed = hash([run.random.seed, "bet", run.floor_number])
	var chosen: Array = []
	while chosen.size() < OFFERS:
		chosen.append(pool.pop_at(picker.randi() % pool.size()))
	return chosen


func spot() -> Variant:
	return _sign.position if _sign else null


func accept(id: String) -> void:
	var hero: Node2D = run.hero()
	run.bet = {"limit": limit_of(id), "essence": run.essence, "time": run._time, "taken": hero.taken,
		"floor": run.floor_number + int(ALL[id]["ahead"]), "boss_at": -1.0, "boss_taken": 0.0}
	run.contract = id
	if ALL[id]["watch"] == "frail":
		var cut: float = roundf(hero.max_hp * (1.0 - FRAIL_SHARE))
		hero.max_hp -= cut
		hero.hp = minf(hero.hp, hero.max_hp)
		run.bet["cut"] = cut
	run.effect("fx-teleport", _sign.position)
	_sign.queue_free()
	_tag.queue_free()
	_sign = null
	Sound.play("quest")
	run.toast(words(id))


## How much of the limit is spent, or what is left to see; -1 where nothing fills.
func _spent() -> float:
	var bet: Dictionary = run.bet
	match ALL[run.contract]["watch"]:
		"time":
			return run._time - bet["time"]
		"taken":
			return run.hero().taken - bet["taken"]
		"boss_time":
			return run._time - bet["boss_at"] if bet["boss_at"] >= 0 else -1.0
		"boss_taken":
			return run.hero().taken - bet["boss_taken"] if bet["boss_at"] >= 0 else -1.0
	return -1.0


## What the widget of the HUD shows: the words, how much of the limit is spent
## (below zero when there is no limit to fill) and nothing once it is over.
func progress() -> Array:
	if not active():
		return []
	var row: Dictionary = ALL[run.contract]
	var head := "BET x%.1f  " % row["mult"]
	if run.bet.get("lost", false):
		return [head + "lost: -%d essence" % debt(run.contract, run.bet, run.essence), -1.0]
	var limit: float = run.bet["limit"]
	var spent := _spent()
	var share := spent / limit if limit > 0 and spent >= 0 else -1.0
	match row["watch"]:
		"time", "boss_time":
			if spent < 0:
				return [head + "boss in %d s once it wakes" % int(limit), -1.0]
			var left := int(maxf(limit - spent, 0))
			return [head + "%d:%02d left" % [left / 60, left % 60], share]
		"taken", "boss_taken":
			if spent < 0:
				return [head + "boss fight: under %d damage" % int(limit), -1.0]
			return [head + "damage %d / %d" % [int(spent), int(limit)], share]
		"ability":
			return [head + "no ability", -1.0]
		"swap":
			return [head + "no weapon swap", -1.0]
	return [head + "max HP -25%", -1.0]


func step() -> void:
	# Close by, the action's own word stands where the sign hangs.
	if _sign and is_instance_valid(_tag):
		_tag.visible = run.hero().position.distance_to(_sign.position) > 30
	if not active() or run.bet.get("lost", false) or not ALL[run.contract]["watch"] in ["time", "taken", "boss_time", "boss_taken"]:
		return
	if _spent() >= run.bet["limit"]:
		_fail()


## The floor boss has woken: the fight's own bets are counted from here.
func boss_began() -> void:
	if active() and run.floor_number == int(run.bet["floor"]):
		run.bet["boss_at"] = run._time
		run.bet["boss_taken"] = run.hero().taken


func used_ability() -> void:
	if active() and ALL[run.contract]["watch"] == "ability":
		_fail()


func swapped() -> void:
	if active() and ALL[run.contract]["watch"] == "swap":
		_fail()


## Called when a floor boss falls.
func judge() -> void:
	if not active() or run.floor_number < int(run.bet["floor"]):
		return
	var lost: bool = run.bet.get("lost", false)
	var sum := debt(run.contract, run.bet, run.essence) if lost else _stake(run.contract, run.bet, run.essence)
	_give_back()
	run.essence += -sum if lost else sum
	run.contract = "failed" if lost else "done"
	run.bet = {}
	if lost:
		run.toast("The bet didn't pay off" + (": -%d essence" % sum if sum > 0 else ""))
		Sound.play("block")
		_collect(sum > 0)
	else:
		run.toast("Bet won: +%d essence" % sum)
		Sound.play("achievement")


func _fail() -> void:
	if run.bet.get("lost", false):
		return
	run.bet["lost"] = true
	run.toast("The bet is lost. The bookie settles at the boss")
	Sound.play("block")


## The bookie steps up beside the hero, takes his due and is gone.
func _collect(paid: bool) -> void:
	var at: Vector2 = run.hero().position
	var side := 34.0 if at.x < run._room.SIZE.x / 2 else -34.0
	var bookie: AnimatedSprite2D = run._sprite("npc-bookie-take", run._room.free_near(at + Vector2(side, 0)))
	bookie.flip_h = side < 0
	var shown := bookie.create_tween()
	shown.tween_interval(1.6)
	shown.tween_property(bookie, "modulate:a", 0.0, 0.4)
	shown.tween_callback(bookie.queue_free)
	if not paid:
		return
	# The essence leaves the hero for the bookie's pocket.
	for i in 6:
		# The same sign the essence wears on the HUD.
		var mote := Sprite2D.new()
		var picture := AtlasTexture.new()
		picture.atlas = Hud.ICONS
		picture.region = Rect2(Hud.ESSENCE % 10 * 24, Hud.ESSENCE / 10 * 24, 24, 24)
		mote.texture = picture
		mote.scale = Vector2.ONE * 0.5
		mote.position = at + Vector2.from_angle(TAU * i / 6) * 10.0
		run._world.add_child(mote)
		mote.z_index = 15
		var flight := mote.create_tween()
		flight.tween_interval(0.15 * i)
		flight.tween_property(mote, "position", bookie.position + Vector2(0, -12), 0.6)
		flight.tween_callback(mote.queue_free)


func _give_back() -> void:
	if run.bet.has("cut"):
		run.hero().max_hp += run.bet["cut"]
		run.hero().heal(run.bet["cut"])
