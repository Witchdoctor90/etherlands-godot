extends RefCounted
## The signature moves and arenas of the second to fifth floor bosses: golem, skeleton king,
## reaper, hydra and on. A boss passes itself in; the shapes are those of game/telegraph.gd.

const CENTRE := Vector2(240, 135)
const MOVES := ["shards", "souls", "scythe", "spit", "vortex", "ram", "stomp", "spears", "tomes",
	"breath", "gust", "laser", "spores", "goldrain", "tentacles", "eyes"]
## The pose a move is played with: true is casting, false is striking.
const CASTING := ["shards", "souls", "spit", "vortex", "spears", "tomes", "breath", "laser", "spores", "goldrain", "eyes"]
## Seconds between the blows the room itself deals in a later phase.
const AMBIENT := {"skking": 7.0, "pharaoh": 6.0, "scarab": 6.0, "mammoth": 2.2, "archivist": 7.0, "mech": 3.5}
const CORNERS: Array[Vector2] = [Vector2(36, 40), Vector2(444, 40), Vector2(444, 236), Vector2(36, 236)]
const PUSH_TIME := 1.0
const RAM_SPEED := 420.0


## Queues the steps of a signature move; false when the name is not one of them.
static func queue(boss: Node2D, move: String, enraged: bool) -> bool:
	if not move in MOVES:
		return false
	match move:
		"shards":
			for i in (6 if enraged else 4):
				_add(boss, 0.15 if i == 0 else 0.3, "shard", i)
			_add(boss, 1.0, "wait")
		"souls":
			for i in (3 if enraged else 2):
				_add(boss, 0.2 if i == 0 else 1.3, "wall", i)
			_add(boss, 1.0, "wait")
		"scythe":
			for i in (3 if enraged else 2):
				_add(boss, 0.15 if i == 0 else 0.35, "scythe", i)
				_add(boss, 0.8, "blink", i)
		"spit":
			for i in (5 if enraged else 3):
				_add(boss, 0.15 if i == 0 else 0.45, "spit", i)
			_add(boss, 0.7, "wait")
		"vortex":
			_add(boss, 0.2, "vortex")
			_add(boss, 1.6, "wait")
		"ram":
			for i in (4 if enraged else 3):
				_add(boss, 0.15 if i == 0 else 0.25, "sight_far", i)
				_add(boss, 0.7, "thrust_far", i)
				_add(boss, 0.95, "wait")
		"stomp":
			for i in (5 if enraged else 4):
				_add(boss, 0.2 if i == 0 else 0.5, "stomp", i)
			_add(boss, 1.0, "wait")
		"spears":
			for i in (3 if enraged else 2):
				_add(boss, 0.2 if i == 0 else 1.1, "spears", i)
			_add(boss, 1.0, "wait")
		"tomes":
			for i in (44 if enraged else 30):
				_add(boss, 0.15 if i == 0 else 0.07, "tome", i)
		"breath":
			_add(boss, 0.15, "breath")
			_add(boss, 2.6 if enraged else 2.3, "wait")
			if enraged:
				_add(boss, 0.1, "breath", 1)
				_add(boss, 2.4, "wait")
		"gust":
			_add(boss, 0.15, "gust")
			for i in (3 if enraged else 2):
				_add(boss, 0.45, "ring", i)
		"laser":
			_add(boss, 0.15, "laser")
			_add(boss, 3.8 if enraged else 3.1, "wait")
		"spores":
			_add(boss, 0.15, "spores")
			for i in (6 if enraged else 4):
				_add(boss, 0.3, "shroom", i)
			_add(boss, 1.2, "wait")
		"goldrain":
			for i in (20 if enraged else 14):
				_add(boss, 0.15 if i == 0 else 0.12, "gold", i)
			_add(boss, 1.0, "wait")
		"tentacles":
			for i in (4 if enraged else 3):
				_add(boss, 0.15 if i == 0 else 0.75, "tentacle", i)
			_add(boss, 0.9, "wait")
		"eyes":
			for i in (3 if enraged else 2):
				_add(boss, 0.15 if i == 0 else 2.0, "eyes", i)
			_add(boss, 2.0, "wait")
	return true


static func _add(boss: Node2D, delay: float, what: String, index := 0) -> void:
	boss._waves.append([delay, what, index])


## Plays one step of a signature move.
static func play(boss: Node2D, hero: Node2D, what: String, index: int) -> void:
	var damage: float = boss.damage
	var enraged: bool = boss._enraged_attack
	var at: Vector2 = boss.position
	var toward: Vector2 = at.direction_to(hero.position)
	match what:
		"shard":
			var spot: Vector2 = boss.ahead(hero, 0.8) if index % 2 == 0 else _scattered(hero.position, 0.0, 50.0)
			boss.tell.emit({"kind": "circle", "position": spot, "radius": 24.0, "fill": 0.9, "damage": damage * 0.8})
			# The crystal stays where it fell; from the second phase on it bursts later.
			if index % 2 == 0:
				_later(boss, {"kind": "cover", "position": spot, "sprite": "pr-crystal-%d" % (1 + index % 4), "fill": 6.0,
					"harm": damage * 0.7 if boss.phase >= 2 else 0.0}, 0.95)
		"wall":
			Sound.play("bossattack")
			# A row of shots from one side, with one way through near the hero.
			var right := index % 2 == 1
			var gap := clampf(hero.position.y + randf_range(-48.0, 48.0), 44.0, 228.0)
			var y := 24.0
			while y <= 248.0:
				if absf(y - gap) > 22.0:
					boss.shoot.emit(boss.projectile(), Vector2(458.0 if right else 22.0, y),
						Vector2.LEFT if right else Vector2.RIGHT, 95.0, damage * 0.6, "")
				y += 14.0
		"scythe":
			Sound.play("sword")
			boss.tell.emit({"kind": "cone", "position": at, "radius": 165.0, "half": 1.25, "direction": boss.lead(hero, 0.6), "fill": 0.75, "damage": damage})
		"blink":
			Sound.play("teleport")
			var behind: Vector2 = hero.position + toward * 60.0
			if boss.room:
				behind = boss.room.free_near(behind.clamp(boss.room.inner().position + Vector2(20, 24), boss.room.inner().end - Vector2(20, 16)))
			boss.position = behind
		"spit":
			Sound.play("bossattack")
			var turns := [-0.6, 0.0, 0.6, -0.3, 0.3]
			var way: Vector2 = boss.lead(hero, 0.5).rotated(turns[index % turns.size()])
			boss.tell.emit({"kind": "cone", "position": at, "radius": 150.0, "half": 0.3, "direction": way, "fill": 0.6, "damage": damage * 0.8})
			_later(boss, {"kind": "puddle", "position": at + way * 100.0, "radius": 24.0, "fill": 6.0, "harm": damage * 0.4,
				"sprite": "dec-pud-acid"}, 0.62)
		"vortex":
			Sound.play("summon")
			for i in (3 if enraged else 2):
				boss.tell.emit({"kind": "chaser", "position": at + Vector2.from_angle(TAU * i / 3.0) * 30.0, "radius": 18.0,
					"speed": 48.0 + 8.0 * i, "fill": 4.5, "harm": damage * 0.6, "sprite": "fx-tornado"})
		"sight_far":
			toward = boss.lead(hero, 0.7)
			boss._aimed_lunge = toward
			boss.tell.emit({"kind": "line", "position": at, "direction": toward, "length": _to_wall(at, toward), "width": 36.0,
				"fill": 0.7, "damage": damage})
		"thrust_far":
			Sound.play("bossattack")
			boss._charge = boss._aimed_lunge * RAM_SPEED
			boss._charge_left = _to_wall(at, boss._aimed_lunge) / RAM_SPEED
		"stomp":
			Sound.play("rockfall")
			boss.tell.emit({"kind": "wave", "position": at, "radius": 260.0, "speed": 135.0, "damage": damage * 0.7})
		"spears":
			Sound.play("bossattack")
			# Lanes of ice across the room, leaving two to stand in.
			var standing := index % 2 == 1
			var lanes := 14 if standing else 8
			var mine := int((hero.position.x if standing else hero.position.y) / 32.0)
			var open := clampi(mine + (1 if randf() < 0.5 else -1), 0, lanes - 1)
			for i in lanes:
				if i == open or i == open + (1 if open < lanes - 1 else -1):
					continue
				var from := Vector2(16.0 + 32.0 * i + 16.0, 16.0) if standing else Vector2(16.0, 16.0 + 32.0 * i + 16.0)
				boss.tell.emit({"kind": "line", "position": from, "direction": Vector2.DOWN if standing else Vector2.RIGHT,
					"length": 260.0 if standing else 448.0, "width": 26.0, "fill": 0.9, "damage": damage * 0.8})
		"tome":
			var from := at + Vector2(0, -boss.radius)
			for arm in (3 if enraged else 2):
				boss.shoot.emit(boss.projectile(), from, Vector2.from_angle(index * 0.27 + TAU * arm / (3 if enraged else 2)),
					80.0, damage * 0.5, "")
		"breath":
			Sound.play("roar")
			var side := 1.0 if index == 0 else -1.0
			boss.tell.emit({"kind": "breath", "position": at, "radius": 190.0, "half": 0.28, "direction": toward.rotated(-1.0 * side),
				"spin": 1.3 * side, "fill": 0.7, "life": 1.5, "damage": damage * 0.8})
		"gust":
			Sound.play("teleport")
			boss._pushing = PUSH_TIME
			boss.tell.emit({"kind": "blow", "position": at, "radius": 130.0, "fill": PUSH_TIME})
		"laser":
			Sound.play("bossattack")
			# It is lit ahead of a running hero and comes to meet it.
			var across: float = toward.cross(boss._heading)
			var turn := -signf(across) if absf(across) > 15.0 else 1.0 if randf() < 0.5 else -1.0
			for i in (2 if enraged else 1):
				boss.tell.emit({"kind": "beam", "position": at, "direction": toward.rotated(-0.8 * turn + PI * i), "length": 420.0,
					"width": 14.0, "spin": 0.95 * turn, "fill": 0.9, "life": 2.6 if enraged else 2.0, "damage": damage * 0.8})
		"spores":
			Sound.play("summon")
			for i in (3 if enraged else 2):
				boss.tell.emit({"kind": "chaser", "position": at + Vector2.from_angle(TAU * i / 3.0) * 34.0, "radius": 26.0,
					"speed": 24.0 + 6.0 * i, "fill": 5.0, "harm": damage * 0.4, "sprite": "fx-wx-spore"})
		"shroom":
			boss.tell.emit({"kind": "circle", "position": boss.ahead(hero, 1.0) if index % 2 == 0 else _scattered(hero.position, 0.0, 60.0),
				"radius": 30.0, "fill": 1.1, "damage": damage * 0.8})
		"gold":
			var spot: Vector2 = boss.ahead(hero, 0.85) if index % 4 == 0 else hero.position if index % 4 == 2 else Vector2(randf_range(30.0, 450.0), randf_range(32.0, 244.0))
			boss.tell.emit({"kind": "circle", "position": spot, "radius": 24.0, "fill": 0.85, "damage": damage * 0.7})
		"tentacle":
			Sound.play("bossattack")
			# Two arms from the walls, crossing where the hero will be.
			var cross: Vector2 = boss.ahead(hero, 0.65)
			var first := randf() * TAU
			for i in 2:
				var way := Vector2.from_angle(first + i * 1.6)
				var root: Vector2 = cross - way * _to_wall(cross, -way)
				boss.tell.emit({"kind": "line", "position": root, "direction": way, "length": 520.0, "width": 22.0,
					"fill": 0.75, "damage": damage * 0.8})
		"eyes":
			Sound.play("teleport")
			var first := randf() * TAU
			for i in (4 if enraged else 3):
				var eye: Vector2 = (hero.position + Vector2.from_angle(first + TAU * i / (4 if enraged else 3)) * 120.0) \
					.clamp(Vector2(30, 32), Vector2(450, 244))
				boss.tell.emit({"kind": "beam", "position": eye, "direction": eye.direction_to(boss.ahead(hero, 0.9 if i % 2 == 0 else 0.0)), "length": 300.0,
					"width": 12.0, "spin": 0.3, "fill": 1.0, "life": 0.7, "damage": damage * 0.8, "sprite": "void-eye"})


## What stays on the floor for the rest of the phase.
static func arena(boss: Node2D) -> void:
	var damage: float = boss.damage
	match boss._boss["id"]:
		"golem":
			for offset: Vector2 in [Vector2(-90, -48), Vector2(100, 30), Vector2(-40, 66)]:
				boss.tell.emit({"kind": "cover", "position": CENTRE + offset, "sprite": "pr-crystal-1", "fill": 8.0, "harm": damage * 0.7})
		"skking":
			for offset: Vector2 in [Vector2(-150, -60), Vector2(150, -60), Vector2(0, 80)]:
				boss.tell.emit({"kind": "prop", "position": CENTRE + offset, "sprite": "pr-grave-round", "fill": INF})
		"reaper":
			boss.tell.emit({"kind": "dark", "position": CENTRE, "radius": 92.0, "fill": INF})
		"hydra":
			for offset: Vector2 in [Vector2(-120, -40), Vector2(120, -40), Vector2(0, 64)]:
				boss.tell.emit({"kind": "puddle", "position": CENTRE + offset, "radius": 28.0, "fill": INF, "harm": damage * 0.4,
					"sprite": "dec-pud-acid"})
		"iceq":
			boss.tell.emit({"kind": "ice", "position": CENTRE, "fill": INF})
		"archivist":
			_shelves(boss)
		"dragon":
			for offset: Vector2 in [Vector2(-150, -55), Vector2(150, -55), Vector2(-150, 70), Vector2(150, 70)]:
				boss.tell.emit({"kind": "puddle", "position": CENTRE + offset, "radius": 30.0, "fill": INF, "harm": damage * 0.5,
					"sprite": "dec-pud-lava"})
		"mech":
			for corner: Vector2 in CORNERS:
				boss.tell.emit({"kind": "prop", "position": corner, "sprite": "trap-turret", "fill": INF})
		"myc":
			for offset: Vector2 in [Vector2(-130, -50), Vector2(130, -50), Vector2(0, 75)]:
				boss.tell.emit({"kind": "puddle", "position": CENTRE + offset, "radius": 16.0, "widest": 54.0, "growth": 2.5,
					"fill": INF, "harm": damage * 0.35, "sprite": "dec-pud-poison"})
		"hoarddr":
			for offset: Vector2 in [Vector2(-110, -40), Vector2(110, -40), Vector2(-60, 55), Vector2(60, 55)]:
				boss.tell.emit({"kind": "cover", "position": CENTRE + offset, "sprite": "hoard-prop-coins", "fill": INF})
		"kraken":
			boss.tell.emit({"kind": "shrink", "position": CENTRE, "radius": 240.0 if boss.phase == 2 else 180.0,
				"inner": 125.0 if boss.phase == 2 else 105.0, "speed": 14.0, "fill": INF, "harm": 0.1, "sprite": "water"})
		"beholder":
			boss.tell.emit({"kind": "shrink", "position": CENTRE, "radius": 240.0 if boss.phase == 2 else 180.0,
				"inner": 125.0 if boss.phase == 2 else 105.0, "speed": 14.0, "fill": INF, "harm": 0.1})


## What the room does on its own clock.
static func ambient(boss: Node2D, hero: Node2D) -> void:
	var damage: float = boss.damage
	boss._blows += 1
	match boss._boss["id"]:
		"skking":
			# The dead climb out of a grave, but never more than a handful at once.
			if not boss.crowd.is_valid() or boss.crowd.call() < 4:
				var graves := [Vector2(-150, -60), Vector2(150, -60), Vector2(0, 80)]
				boss.summon.emit(boss._boss["helper"], CENTRE + graves[boss._blows % graves.size()])
		"pharaoh":
			# Orange punishes standing still, blue punishes moving.
			boss.tell.emit({"kind": "curse", "position": CENTRE, "still": boss._blows % 2 == 0, "fill": 1.4, "damage": damage * 0.6})
		"scarab":
			var corner: Vector2 = CORNERS[boss._blows % CORNERS.size()]
			boss.tell.emit({"kind": "wave", "position": corner, "radius": 520.0, "speed": 90.0, "damage": damage * 0.5})
		"mammoth":
			for i in 2:
				var spot: Vector2 = boss.ahead(hero, 0.9) if i == 0 else _scattered(hero.position, 20.0, 70.0)
				boss.tell.emit({"kind": "circle", "position": spot, "radius": 22.0, "fill": 1.0, "damage": damage * 0.5})
		"archivist":
			_shelves(boss)
		"mech":
			var corner: Vector2 = CORNERS[boss._blows % CORNERS.size()]
			boss.shoot.emit(boss.projectile(), corner, corner.direction_to(boss.ahead(hero, corner.distance_to(hero.position) / 120.0 * 0.8)), 120.0, damage * 0.5, "")


## Shelves that stand for a while, then turn up somewhere else.
static func _shelves(boss: Node2D) -> void:
	var places := [Vector2(-130, -48), Vector2(-60, 40), Vector2(0, -56), Vector2(60, 40), Vector2(130, -48), Vector2(-150, 50),
		Vector2(150, 50), Vector2(0, 70)]
	places.shuffle()
	for i in 4:
		boss.tell.emit({"kind": "cover", "position": CENTRE + places[i], "sprite": "pr-bookshelf", "fill": 6.0})


## A shape that follows a little after, unless the fight has moved on by then.
static func _later(boss: Node2D, shape: Dictionary, delay: float) -> void:
	var phase: int = boss.phase
	boss._later.append([delay, shape, phase])


static func _scattered(around: Vector2, near: float, far: float) -> Vector2:
	var spot := around + Vector2.from_angle(randf() * TAU) * randf_range(near, far)
	return spot.clamp(Vector2(26, 28), Vector2(454, 248))


## How far it is to the wall in a direction.
static func _to_wall(from: Vector2, way: Vector2) -> float:
	var best := 520.0
	if way.x != 0:
		best = minf(best, ((464.0 if way.x > 0 else 16.0) - from.x) / way.x)
	if way.y != 0:
		best = minf(best, ((256.0 if way.y > 0 else 16.0) - from.y) / way.y)
	return maxf(best, 0.0)
