extends RefCounted
## The second form of each hero's ability, opened by mastery. It replaces numbers and
## behaviour of the first one; the player switches between them for free.

const Talents := preload("res://game/talents.gd")
const Skins := preload("res://game/skins.gd")
const OutfitFx := preload("res://game/outfit_fx.gd")
const Reactions := preload("res://game/reactions.gd")
const Projectile := preload("res://game/projectile.gd")

## Mastery rank that opens it.
const OPENS_AT := 2
const ALL := {
	"knight": {"name": "Rampart", "kind": "rampart", "cost": 18, "cooldown": 10, "damage": 18, "radius": 44, "status": "stun",
		"text": "Erases nearby shots, shields 2 s"},
	"mage": {"name": "Gravity Well", "kind": "well", "cost": 24, "cooldown": 10, "damage": 12, "radius": 60, "status": "",
		"text": "A well drags foes in, grinds them"},
	"archer": {"name": "Piercing Volley", "kind": "volley", "cost": 21, "cooldown": 8, "damage": 16, "radius": 0, "status": "",
		"text": "9 arrows that pierce through foes"},
	"rogue": {"name": "Smoke Step", "kind": "smoke", "cost": 15, "cooldown": 7, "damage": 9, "radius": 44, "status": "poison",
		"text": "Leap back, leave stunning poison"},
	"priest": {"name": "Sanctuary", "kind": "sanctuary", "cost": 27, "cooldown": 14, "damage": 10, "radius": 52, "status": "",
		"text": "Holy ground mends you, burns foes"},
	"engineer": {"name": "Tesla Coil", "kind": "coil", "cost": 30, "cooldown": 15, "damage": 6, "radius": 72, "status": "stun",
		"text": "A coil shocks all around for 8 s"},
}
## How long the lasting ones stay, seconds.
const TIME := {"well": 3.0, "smoke": 2.5, "sanctuary": 5.0, "coil": 8.0}
const SHIELD := 2.0
const ERASE_REACH := 96.0
## A second inside the sanctuary gives back this share of full health.
const MENDING := 0.04

## The well and the sanctuary that are standing: [kind, place, reach, seconds left, wait]
var _standing: Array = []


static func open(hero: String) -> bool:
	return Talents.mastery(hero) >= OPENS_AT


static func on(hero: String) -> bool:
	return open(hero) and bool(SaveGame.data.get("variant", {}).get(hero, false))


static func toggle(hero: String) -> bool:
	if not open(hero):
		return false
	var chosen: Dictionary = SaveGame.data.get("variant", {})
	chosen[hero] = not on(hero)
	SaveGame.data["variant"] = chosen
	SaveGame.save()
	return true


## The row of the ability a hero goes into the run with.
static func ability(hero: String, first: Dictionary) -> Dictionary:
	if not on(hero):
		return first
	var row := first.duplicate()
	row.merge(ALL[hero], true)
	return row


func clear() -> void:
	_standing.clear()


func cast(combat: RefCounted, hero: Node2D, row: Dictionary, damage: float) -> void:
	var run: Node = combat.run
	var here: Vector2 = hero.position
	var kind: String = row["kind"]
	var radius: float = row["radius"]
	var at: Vector2 = hero.target.position if hero.target else here + hero.aim * 60
	var color: Color = combat.ABILITY_COLORS[row["id"]]
	match kind:
		"volley":
			run.impact(here, 30.0, color, {}, 0.7)
		"well", "coil", "sanctuary", "smoke":
			run.impact(at if kind == "well" else here, radius, color, {"hold": TIME[kind]}, 0.7)
		"rampart":
			run.impact(here, radius, color, {"cracked": true})
			run.impact(here, ERASE_REACH, Color("aef4ff"), {"hold": 0.1}, 0.0)
	match kind:
		"rampart":
			var wall := Skins.effect(row["id"], "rampart")
			if wall != "":
				OutfitFx.lasting(run.world(), wall, here, SHIELD, 6)
			else:
				run.effect("fx-shockwave", here)
			run.erase_hostile(here, ERASE_REACH)
			hero.shield(SHIELD)
			combat._burst(here, radius, damage, row["status"])
		"well":
			combat.add_zone(at, radius, damage, "", 0.0, TIME[kind], "fx-storm-glyph")
			combat.faint_zone()
			_suit(run, row["id"], "well", at, TIME[kind])
			_standing.append([kind, at, radius, TIME[kind], 0.0])
		"volley":
			var fan := Skins.effect(row["id"], "volley")
			if fan != "":
				run.effect(fan, here + Vector2(0, -6)).rotation = hero.aim.angle()
			for i in 9:
				var shot := Projectile.new()
				shot.setup("bullet", hero.aim.rotated((i - 4) * 0.12), 300.0, damage)
				shot.position = here + Vector2(0, -6)
				shot.pierce = 3
				shot.life = 0.8
				shot.set_meta(&"echo", true)
				run.add_shot(shot)
		"smoke":
			if not _suit(run, row["id"], "smoke", here, TIME[kind]):
				run.effect("hero-shadow", here)
			combat.add_zone(here, radius, damage, row["status"], 1.0, TIME[kind], "fx-storm-glyph", "poison")
			combat.faint_zone()
			for enemy: Node2D in run.enemies():
				if enemy.is_awake() and here.distance_to(enemy.position) <= radius + enemy.radius:
					enemy.afflict("stun")
			hero.blink(-hero.aim * 80)
		"sanctuary":
			combat.add_zone(here, radius, damage, "", 0.0, TIME[kind], "fx-storm-glyph")
			combat.faint_zone()
			_suit(run, row["id"], "sanctuary", here, TIME[kind])
			_standing.append([kind, here, radius, TIME[kind], 0.0])
		"coil":
			if not _suit(run, row["id"], "tesla", here, TIME[kind], 6):
				run.effect("fx-holo", here)
			combat.add_zone(here, radius, damage, row["status"], 0.15, TIME[kind], "fx-storm-glyph", "storm")
			combat.faint_zone()


## The outfit's picture of a lasting area; false when the hero wears none for it.
func _suit(run: Node, hero: String, kind: String, at: Vector2, time: float, appear := 0) -> bool:
	var sprite := Skins.effect(hero, kind)
	if sprite == "":
		return false
	OutfitFx.lasting(run.world(), sprite, at, time, appear)
	return true


func step(combat: RefCounted, delta: float) -> void:
	var run: Node = combat.run
	for one: Array in _standing.duplicate():
		one[3] -= delta
		one[4] -= delta
		if one[3] <= 0:
			_standing.erase(one)
			continue
		if one[4] > 0:
			continue
		if one[0] == "well":
			one[4] = 0.2
			for enemy: Node2D in run.enemies():
				var away: float = enemy.position.distance_to(one[1])
				if enemy.is_awake() and away > 8.0 and away <= one[2] + enemy.radius:
					enemy.hit(0.0, enemy.position.direction_to(one[1]) * Reactions.force(12))
		else:
			one[4] = 1.0
			var hero: Node2D = run.hero()
			if hero.position.distance_to(one[1]) <= one[2]:
				hero.heal(hero.max_hp * MENDING)
				run.effect("fx-heal", hero.position + Vector2(0, -10))
