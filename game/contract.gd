extends RefCounted
## A condition taken on at the start of a run, for double essence. It is judged
## when the boss of the second floor falls: a goal for the next quarter hour.

const FLOOR := 2
const SWIFT_TIME := 720.0
const DAMAGE_LIMIT := 120.0
const BOLD_SHARE := 0.75
## id -> what it asks
const ALL := {
	"swift": "floor 2 boss within 12 min",
	"careful": "under 120 damage to floor 2",
	"bold": "75% max HP until floor 2",
}
## id -> [what to do, what breaking it or taking it costs], as the offer spells it out
const TERMS := {
	"swift": ["Beat the floor 2 boss within 12 minutes.", "Too slow: the bonus is lost."],
	"careful": ["Take under 120 damage until the floor 2 boss falls.", "Take more: the bonus is lost."],
	"bold": ["Beat the floor 2 boss with less health.", "Max HP -25% until that boss falls."],
}
const REWARD := "Reward: the essence you carry then is doubled."

var run: Node
var _sign: Node2D
var _tag: Label


func words(id: String) -> String:
	return "Pact: %s, 2x essence" % ALL[id]


## The scroll in the first room of a run.
func begin(info: Dictionary) -> void:
	_sign = null
	if info["type"] == "start" and run.floor_number == 1 and run.stage == 1 and run.mode != "rush" and run.contract == "":
		_sign = run._sprite("it-scroll-2", run._room.SIZE / 2 + Vector2(0, -52))
		_sign.scale = Vector2(1.5, 1.5)
		_tag = Label.new()
		_tag.text = "PACT x2"
		_tag.add_theme_font_size_override("font_size", 8)
		_tag.add_theme_color_override("font_color", Color("d9b8ff"))
		_tag.add_theme_color_override("font_outline_color", Color("0b0816"))
		_tag.add_theme_constant_override("outline_size", 3)
		_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tag.size = Vector2(64, 12)
		_tag.position = _sign.position + Vector2(-32, -46)
		_tag.z_index = 20
		run._world.add_child(_tag)


func offer() -> String:
	var ids: Array = ALL.keys()
	return ids[absi(hash([run.random.seed, "contract"])) % ids.size()]


func spot() -> Variant:
	return _sign.position if _sign else null


func accept() -> void:
	var id := offer()
	run.contract = id
	run.contract_from = run.hero().taken
	if id == "bold":
		var hero: Node = run.hero()
		var cut: float = roundf(hero.max_hp * (1.0 - BOLD_SHARE))
		hero.max_hp -= cut
		hero.hp = minf(hero.hp, hero.max_hp)
		run.contract_from = cut
	_sign.queue_free()
	_tag.queue_free()
	_sign = null
	Sound.play("quest")
	run.toast(words(id))


## What the chip of the HUD shows: the words, how much of the limit is spent
## (below zero when there is no limit to fill) and nothing once it is over.
func progress() -> Array:
	match run.contract:
		"swift":
			var left := int(maxf(SWIFT_TIME - run._time, 0))
			return ["PACT  floor 2 boss  %d:%02d left" % [left / 60, left % 60], run._time / SWIFT_TIME]
		"careful":
			var taken: float = run.hero().taken - run.contract_from
			return ["PACT  damage %d / %d" % [int(taken), int(DAMAGE_LIMIT)], taken / DAMAGE_LIMIT]
		"bold":
			return ["PACT  max HP -25% until floor 2 boss", -1.0]
	return []


func step() -> void:
	match run.contract:
		"swift":
			if run._time > SWIFT_TIME:
				_fail()
		"careful":
			if run.hero().taken - run.contract_from >= DAMAGE_LIMIT:
				_fail()


## Called when a floor boss falls.
func judge() -> void:
	if not run.contract in ALL or run.floor_number < FLOOR:
		return
	if run.contract == "bold":
		run.hero().max_hp += run.contract_from
		run.hero().heal(run.contract_from)
	run.contract = "done"
	run.essence *= 2
	run.toast("Contract kept: essence doubled")
	Sound.play("achievement")


func _fail() -> void:
	run.contract = "failed"
	run.toast("Contract failed")
	Sound.play("block")
