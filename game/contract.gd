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

var run: Node
var _sign: Node2D


func words(id: String) -> String:
	return "Pact: %s, 2x essence" % ALL[id]


## The scroll in the first room of a run.
func begin(info: Dictionary) -> void:
	_sign = null
	if info["type"] == "start" and run.floor_number == 1 and run.stage == 1 and run.mode != "rush" and run.contract == "":
		_sign = run._sprite("it-scroll-2", run._room.SIZE / 2 + Vector2(0, -52))
		_sign.scale = Vector2(1.5, 1.5)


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
	_sign = null
	Sound.play("quest")
	run.toast(words(id))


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
