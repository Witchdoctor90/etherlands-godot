extends RefCounted
## One fight room of a stage sets a condition. Meeting it fills the chest
## further; failing costs nothing but that.

const SURVIVE_TIME := 25.0
const SWIFT_TIME := 30.0
## Time to read what is asked before the foes come.
const INTRO := 2.5
## kind -> [name, what to do]
const WORDS := {
	"survive": ["TRIAL: HOLD OUT", "Stay alive for 25 seconds"],
	"clean": ["TRIAL: UNTOUCHED", "Clear the room without taking damage"],
	"swift": ["TRIAL: AGAINST TIME", "Clear the room within 30 seconds"],
}
const REWARD := "Win for a richer chest: gems and a passive item"

var run: Node
var kind := ""
var won := false
## How long the announcement still stands, and what it says: [title, line, colour].
var notice := []
var notice_left := 0.0
var _left := 0.0
var _taken := 0.0


func begin(info: Dictionary) -> void:
	kind = ""
	won = false
	notice_left = 0.0
	if info["type"] != "fight" or info["cleared"] or run.mode == "rush":
		return
	kind = info.get("trial", "")
	if kind == "":
		return
	_left = SURVIVE_TIME if kind == "survive" else SWIFT_TIME
	_taken = run.hero().taken
	run._next_wave = INTRO
	_say(WORDS[kind][0], WORDS[kind][1], Color("ffe45e"), INTRO)


func step(delta: float) -> void:
	notice_left -= delta
	if kind == "":
		return
	# Nothing counts until the first foes are there.
	if notice_left > 0 and run.enemies().is_empty():
		_taken = run.hero().taken
		return
	match kind:
		"clean":
			if run.hero().taken > _taken:
				_fail()
		"swift":
			_left -= delta
			if _left <= 0:
				_fail()
		"survive":
			_left -= delta
			# Foes keep coming until the time is up, and then they all fall.
			if _left > 0:
				run._waves_left = maxi(run._waves_left, 1)
			else:
				run._waves_left = 0
				for enemy: Node2D in run.enemies():
					enemy.hp = 0


## What the chip of the HUD shows: the words and how much of the time is left
## (below zero when nothing runs out).
func progress() -> Array:
	match kind:
		"clean":
			return ["TRIAL  take no damage", -1.0]
		"swift":
			return ["TRIAL  clear the room  %ds" % ceili(maxf(_left, 0)), _left / SWIFT_TIME]
		"survive":
			return ["TRIAL  hold out  %ds" % ceili(maxf(_left, 0)), _left / SURVIVE_TIME]
	return []


## Called when the room is clear; true if the condition was met.
func finish() -> bool:
	if kind == "":
		return false
	kind = ""
	won = true
	_say("TRIAL WON", "Open the chest for the prize", Color("5cf07f"), 2.0)
	Sound.play("achievement")
	return true


func reward(into: Dictionary) -> void:
	if not won:
		return
	won = false
	var loot: RefCounted = run.loot
	into["items"].append_array([loot.pick(["gem"]), loot.pick(["gem"]), loot.roll_passive(run.floor_number)])
	if into["weapon"] == "" and run.spare_arm():
		into["weapon"] = loot.roll_weapon(run.floor_number, run.hero().weapons, "rare")


func _fail() -> void:
	kind = ""
	_say("TRIAL FAILED", "No extra prize this time", Color("ff5c6c"), 1.6)
	Sound.play("block")


func _say(title: String, line: String, color: Color, seconds: float) -> void:
	notice = [title, line, color, REWARD if kind != "" else ""]
	notice_left = seconds
