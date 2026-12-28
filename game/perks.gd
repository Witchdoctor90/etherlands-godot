extends RefCounted
## What each legendary weapon does that no other does. A weapon is named by its id,
## and no two entries share a trick.

const Reactions := preload("res://game/reactions.gd")
const Projectile := preload("res://game/projectile.gd")

## weapon -> what the card says
const ALL := {
	"st-12": "Every 6th hit stops the foe in time",
	"st-21": "Hits mend you, once a second",
	"st-23": "Every 5th hit drops a second sun",
	"st-27": "Critical hits rain stars on two more",
	"st-30": "+60% to unhurt foes",
	"wd-20": "A kill leaves a poison cloud",
	"tm-19": "The slain burst and hurt their kin",
	"tm-20": "Every 4th hit strikes twice",
	"ob-06": "Hits drag other foes to the struck one",
	"ob-08": "Every 8th hit hatches a ring of fire",
	"gn-10": "Weak foes are erased outright",
	"gn-12": "Every 3rd hit hurls the foe away",
	"bl-13": "A kill gives back 3 energy",
	"bl-14": "Every 3rd hit on one foe is doubled",
	"bl-16": "Unbroken hits grow up to +40%",
	"bl-18": "+50% while you are unhurt",
	"rl-21": "Every 7th hit stuns all around",
	"sf-03": "The farther, the harder: up to +80%",
	"sf-07": "Hits leap to one more foe",
	"sf-10": "Hits drag the foe towards you",
	"sf-31": "A kill launches three rockets",
	"sf-32": "Hits paint a random element",
	"sf-33": "Every 4th hit quakes the ground",
	"hb-08": "Slowed foes die into ice shards",
	"hb-09": "Each kill adds 2% damage, up to +40%",
}
const HURL := 60
const DRAG := 14
const ERASE_BELOW := 0.15
const STREAK_GAP := 2.0

var combat: RefCounted
var _hits := 0
var _streak := 0
var _last := 0.0
var _mended := 0.0
var _trophies := 0
## foe -> hits taken from the void blade
var _marks := {}


## A new room: nothing is half counted. Trophies stay for the run of the app.
func clear() -> void:
	_hits = 0
	_streak = 0
	_marks.clear()


## The multiplier of a blow before it lands.
func bonus(id: String, enemy: Node2D) -> float:
	var hero: Node2D = combat.run.hero()
	match id:
		"st-30":
			return 1.6 if enemy.full_hp > 0 and enemy.hp >= enemy.full_hp else 1.0
		"bl-14":
			var key := enemy.get_instance_id()
			_marks[key] = int(_marks.get(key, 0)) + 1
			return 2.0 if _marks[key] % 3 == 0 else 1.0
		"bl-16":
			if combat.run._time - _last > STREAK_GAP:
				_streak = 0
			_streak = mini(_streak + 1, 10)
			_last = combat.run._time
			return 1.0 + 0.04 * _streak
		"bl-18":
			return 1.5 if hero.hp >= hero.max_hp else 1.0
		"sf-03":
			return 1.0 + 0.8 * clampf(inverse_lerp(40.0, 200.0, hero.position.distance_to(enemy.position)), 0.0, 1.0)
		"hb-09":
			return 1.0 + 0.02 * _trophies
	return 1.0


## What follows a blow that landed.
func after(id: String, enemy: Node2D, dealt: float, critical: bool) -> void:
	_hits += 1
	var run: Node = combat.run
	var hero: Node2D = run.hero()
	var at: Vector2 = enemy.position
	var died: bool = enemy.hp <= 0
	match id:
		"st-12":
			if _every(6):
				enemy.afflict("stun")
				run.effect("fx-shockwave", at)
		"st-21":
			if run._time - _mended >= 1.0 and hero.hp < hero.max_hp:
				_mended = run._time
				hero.drain(1.0, "perk")
				run.effect("fx-heal", hero.position + Vector2(0, -10))
		"st-23":
			if _every(5):
				run.effect("fx-explosion", at)
				_around(at, 44.0, dealt, "fire", "burn")
		"st-27":
			if critical:
				for other: Node2D in _others(enemy, 120.0).slice(0, 2):
					run.effect("fx-flash", other.position)
					_wound(other, dealt * 0.5)
		"wd-20":
			if died:
				run.effect("fx-nano", at)
				_around(at, 40.0, dealt * 0.2, "poison", "poison", enemy)
		"tm-19":
			if died:
				run.effect("fx-explosion", at)
				_around(at, 40.0, maxf(dealt, enemy.full_hp * 0.3), "blood", "", enemy)
		"tm-20":
			if _every(4):
				_wound(enemy, dealt)
		"ob-06":
			for other: Node2D in _others(enemy, 70.0):
				other.hit(0.0, other.position.direction_to(at) * Reactions.force(DRAG))
		"ob-08":
			if _every(8):
				_ring(at, 8, dealt * 0.5, "fire", enemy)
		"gn-10":
			if not died and not enemy.is_boss and enemy.hp < enemy.full_hp * ERASE_BELOW:
				run.effect("fx-emp", at)
				_wound(enemy, enemy.hp + 1.0)
		"gn-12":
			if _every(3):
				enemy.hit(0.0, hero.position.direction_to(at) * Reactions.force(HURL))
		"bl-13":
			if died:
				hero.energy = minf(hero.energy + 3.0, hero.max_energy)
		"rl-21":
			if _every(7):
				run.effect("fx-shockwave", at)
				for other: Node2D in _others(null, 70.0, at):
					other.afflict("stun")
		"sf-07":
			for other: Node2D in _others(enemy, 90.0).slice(0, 1):
				run.effect("dec-fx-spark", other.position)
				_wound(other, dealt * 0.4)
		"sf-10":
			enemy.hit(0.0, at.direction_to(hero.position) * Reactions.force(DRAG))
		"sf-31":
			if died:
				_ring(at, 3, dealt * 0.5, "fire", enemy)
		"sf-32":
			if not died:
				enemy.touch(["fire", "ice", "storm", "poison"][run.random.randi() % 4])
		"sf-33":
			if _every(4):
				run.effect("fx-shockwave", hero.position)
				run.feel.shake(0.2, 2.5)
				_around(hero.position, 80.0, dealt * 0.6, "", "")
		"hb-08":
			if died and (enemy.status.active.has("slow") or enemy.status.active.has("freeze")):
				_ring(at, 6, dealt * 0.5, "ice", enemy)
		"hb-09":
			if died:
				_trophies = mini(_trophies + 1, 20)


func _every(count: int) -> bool:
	return _hits % count == 0


## Living foes near a point, the closest first; "but" is left out.
func _others(but: Node2D, reach: float, centre := Vector2.INF) -> Array:
	var from := but.position if centre == Vector2.INF else centre
	var found: Array = combat.run.enemies().filter(func(other: Node2D) -> bool:
		return other != but and other.is_awake() and other.hp > 0 and other.position.distance_to(from) <= reach + other.radius)
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.distance_to(from) < b.position.distance_to(from))
	return found


## Damage of a trick: it carries no trick of its own, so nothing chains.
func _wound(enemy: Node2D, amount: float) -> void:
	combat.strike(enemy, amount, Vector2.ZERO, "", 0.0, "", false, false)


func _around(centre: Vector2, reach: float, amount: float, element: String, status: String, but: Node2D = null) -> void:
	for other: Node2D in _others(but, reach, centre):
		combat.strike(other, amount, centre.direction_to(other.position) * 0.5, status, 1.0, element, false, false)


## Small shots thrown out all around.
func _ring(centre: Vector2, count: int, amount: float, element: String, spare: Node2D) -> void:
	for i in count:
		var shot := Projectile.new()
		shot.setup(combat.run.get_node("/root/Data").elements[element]["proj"], Vector2.from_angle(TAU * i / count + 0.3), 180.0, amount)
		shot.position = centre + Vector2(0, -6)
		shot.life = 0.45
		shot.element = element
		shot.set_meta(&"echo", true)
		shot._hit.append(spare)
		combat.run.add_shot(shot)
