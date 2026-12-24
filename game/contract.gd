extends RefCounted
## Bets on oneself. A bookie waits in the first room of every floor and offers three; one
## is held at a time. A bet won multiplies the essence earned while it stood, and a bet
## lost costs only that bonus.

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


## The bookie in the first room of a floor.
func begin(info: Dictionary) -> void:
	_sign = null
	if info["type"] != "start" or run.stage != 1 or run.mode == "rush" or active():
		return
	_sign = run._sprite("npc-merchant-idle", run._room.SIZE / 2 + Vector2(0, -44))
	# The merchant's brother, in the colours of his own trade.
	_sign.modulate = Color(0.85, 0.65, 1.25)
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
	if not active() or not ALL[run.contract]["watch"] in ["time", "taken", "boss_time", "boss_taken"]:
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
	var bonus := int(round((ALL[run.contract]["mult"] - 1.0) * maxf(run.essence - run.bet["essence"], 0)))
	_give_back()
	run.essence += bonus
	run.contract = "done"
	run.bet = {}
	run.toast("Bet won: +%d essence" % bonus)
	Sound.play("achievement")


func _fail() -> void:
	_give_back()
	run.contract = "failed"
	run.bet = {}
	run.toast("Bet lost")
	Sound.play("block")


func _give_back() -> void:
	if run.bet.has("cut"):
		run.hero().max_hp += run.bet["cut"]
		run.hero().heal(run.bet["cut"])
