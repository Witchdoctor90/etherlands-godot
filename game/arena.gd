extends RefCounted
## The arena: one hall, waves without end, one life. Every fifth wave brings a brute and a
## power to choose, every third a weapon; the record is the last wave beaten.

## Seconds between a wave beaten and the next.
const REST := 2.5
const BOSS_EVERY := 5
const WEAPON_EVERY := 3
## Every wave is stronger and fuller than the one before; past the hardest floor the
## foes grow faster still. The crowd stops at what a screen can hold.
const HARDENS := 0.03
const HARDENS_AFTER := 25
const HARDENS_LATE := 0.05
const FILLS := 0.06
const CROWDED := 3.0

var run: Node
var _left := 1.0
var _live := false


## The floor of an arena over the shape of a dungeon room.
static func look() -> Dictionary:
	var row: Dictionary = Data.biomes["dungeon"].duplicate()
	row.merge({"floor": "arena-floor-1", "variants": "arena-floor-2|arena-floor-4", "walls": "arena-wall-1", "dim": 0.55}, true)
	return row


## The wave being fought, or the one that comes next.
func wave() -> int:
	return run.arena_done + 1


## How deep the foes of a wave come from: a floor for every five.
static func tier(number: int) -> int:
	return clampi(1 + (number - 1) / BOSS_EVERY, 1, 5)


## How much more a wave holds than the first one.
static func crowd(number: int) -> float:
	return minf(1.0 + FILLS * (number - 1), CROWDED)


## How much tougher and harder hitting the foes of a wave are.
static func hardness(number: int) -> float:
	return 1.0 + HARDENS * (number - 1) + HARDENS_LATE * maxi(0, number - HARDENS_AFTER)


func begin() -> void:
	_live = false
	_left = 1.0


func step(delta: float) -> void:
	if not run._enemies.is_empty():
		return
	if _live:
		_beaten()
		return
	_left -= delta
	if _left <= 0:
		_bring()


func _bring() -> void:
	var number := wave()
	_live = true
	run.floor_number = tier(number)
	var choices: Array = Data.biomes.values().filter(func(row: Dictionary) -> bool: return int(row["tier"]) == run.floor_number)
	run.biome = choices[run.random.randi() % choices.size()]
	# A weapon left lying is gone once the next wave comes.
	run.loot.discard_arms()
	# Nor is anything else of the last one.
	run._sweep()
	run.toast("Wave %d" % number)
	if number % BOSS_EVERY == 0:
		run._spawn_boss("mini")
		run._boss_entrance()
	else:
		run._waves_left = 1
		run._spawn_wave()


func _beaten() -> void:
	_live = false
	_left = REST
	var number := wave()
	run.arena_done = number
	run.essence += 3 + number / 2
	var hero: Node2D = run.hero()
	hero.heal(hero.max_hp * 0.08)
	hero.energy = hero.max_energy
	run.loot.pull_all()
	Sound.play("quest")
	if number % WEAPON_EVERY == 0:
		run.loot.drop_weapon(run.loot.roll_weapon(tier(number), hero.weapons), run._room.SIZE / 2)
	run.checkpoint()
	# With nothing left to choose there is nothing to ask.
	if number % BOSS_EVERY == 0 and run.any_power():
		run._controls.release()
		run.interact.emit("Boon")
