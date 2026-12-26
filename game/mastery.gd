extends RefCounted
## Mastery of a kind of weapon: enough foes felled with it, and every so many attacks one
## of them comes out as that kind's own special strike. It stays with the player.

const Meta := preload("res://game/meta.gd")
## Foes felled with a kind before it is mastered.
const NEEDED := 150
## Attacks that fill the charge of the special.
const EVERY := 10
## template -> [name, radius, damage against one attack, push (below zero it pulls), foes struck at most (0: all)]
const KINDS := {
	"blade": ["Blade", 54.0, 2.5, 1.5, 0],
	"gauntlet": ["Gauntlet", 48.0, 2.0, 3.0, 0],
	"orb": ["Orb", 60.0, 2.0, -2.0, 0],
	"staff": ["Staff", 46.0, 3.0, 1.0, 0],
	"tome": ["Tome", 72.0, 1.8, 0.5, 0],
	"wand": ["Wand", 110.0, 2.0, 0.5, 4],
}
## These burst around the hero; the rest around the foe aimed at.
const CLOSE: Array[String] = ["blade", "gauntlet"]


static func felled(kind: String) -> int:
	return int(Meta.section("stats").get("type_" + kind, 0))


static func mastered(kind: String) -> bool:
	return KINDS.has(kind) and felled(kind) >= NEEDED


## A foe fell to this kind; true when that was the one that mastered it.
static func credit(kind: String) -> bool:
	if not KINDS.has(kind):
		return false
	Meta.count("type_" + kind)
	return felled(kind) == NEEDED


## How far the way is, in words; "" for a kind with no special.
static func progress(kind: String) -> String:
	if not KINDS.has(kind):
		return ""
	return "Mastered" if mastered(kind) else "Mastery %d/%d" % [felled(kind), NEEDED]


## Counts an attack and lets the special out when the charge is full.
static func attacked(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var kind: String = hero.weapon["template"]
	if not mastered(kind):
		return
	hero.charge = mini(hero.charge + 1, EVERY)
	hero.queue_redraw()
	if hero.charge < EVERY:
		return
	var row: Array = KINDS[kind]
	var run: Node = combat.run
	var near: Node2D = combat._nearest(hero.position, 190.0, [])
	# Kept until there is something to strike.
	if not near or (kind in CLOSE and hero.position.distance_to(near.position) > row[1] + near.radius):
		return
	hero.charge = 0
	var centre: Vector2 = hero.position if kind in CLOSE else near.position
	if row[4] == 0:
		var burst: AnimatedSprite2D = run.effect("fx-mastery-" + kind, centre)
		burst.scale = Vector2.ONE * (row[1] * 2.0 / 64.0)
		burst.z_index = 12
	# The bolt of a wand leaps from the hero over its foes, one after another.
	var last: Vector2 = hero.position
	var struck: Array = []
	var most: int = row[4] if row[4] > 0 else 999
	while struck.size() < most:
		var foe: Node2D = combat._nearest(centre, row[1], struck)
		if not foe:
			break
		struck.append(foe)
		combat.strike(foe, damage * row[2], centre.direction_to(foe.position) * row[3],
			hero.weapon["status"], hero.weapon["chance"], hero.weapon["element"], false, false)
		if row[4] > 0:
			_link(run, "fx-mastery-" + kind, last + Vector2(0, -8), foe.position + Vector2(0, -8))
			last = foe.position
	run.feel.shake(0.15, 1.5)
	Sound.play("magic")


## A bolt stretched between two points.
static func _link(run: Node, sprite: String, from: Vector2, to: Vector2) -> void:
	var bolt: AnimatedSprite2D = run.effect(sprite, (from + to) / 2)
	bolt.rotation = from.angle_to_point(to)
	bolt.scale = Vector2(maxf(from.distance_to(to), 12.0) / 56.0, 0.8)
	bolt.z_index = 12
