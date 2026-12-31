extends RefCounted
## Someone who knows how to play the guard's side world and his fall: every fifth of a second they think of all
## ways to go, a second and a half ahead, and take the best. Used by the bot of the runs and by
## tests/finale.gd, which shows with it that the way can always be ridden.

const STEP := 1.0 / 60.0
## Frames that one choice lasts.
const HOLD := 12

## Of a way being thought through.
class Way:
	var at: Vector2
	var speed: float
	var drift: float
	var ride: float
	var when: float
	var on: int
	var leaps: int
	var ground: float
	## Since when the piece under the feet has been breaking, -1 if it is not.
	var breaking: float
	var broken: Array[int] = []
	var cost := 0.0
	var first := [0.0, false]


## [stick, whether to leap now]. "sees" is the age a blow must have to be noticed, "wide" how many ways
## are followed at once, "deep" how many choices ahead.
static func choose(world: Node2D, sees := 0.2, wide := 10, deep := 8) -> Array:
	if not world._flung.is_empty() or world._ending >= 0:
		return [0.0, false]
	var near: Array[int] = []
	var bumps: Array[int] = []
	for i: int in world.pieces.size():
		if world.holds(i) and world.left_of(i) < 640 and world.left_of(i) + world.pieces[i]["wide"] > 0:
			near.append(i)
			if world.pieces[i]["bump"] != "":
				bumps.append(i)
	var blows: Array = world.blows.filter(func(blow: Dictionary) -> bool: return blow["kind"] != "smash" and blow["age"] > sees)
	var start := Way.new()
	start.at = world.hero_at
	start.speed = world._speed
	start.drift = world._drift
	start.ride = world.ride
	start.when = world.time
	start.on = world._on
	start.leaps = world._leaps
	start.ground = world._ground
	start.breaking = world.CRACK - world.pieces[world._on]["age"] if world._on >= 0 and world.pieces[world._on]["state"] == "crack" else -1.0
	var ways: Array = [start]
	for n in deep:
		var next: Array = []
		for way: Way in ways:
			for leap: bool in ([false, true] if way.leaps < 2 else [false]):
				for push: float in [0.0, 1.0, -1.0]:
					var on := _follow(world, way, push, leap, near, bumps, blows)
					if n == 0:
						on.first = [push, leap]
					next.append(on)
		next.sort_custom(func(a: Way, b: Way) -> bool: return a.cost < b.cost)
		# Ways that have come to the same place count once.
		ways = []
		var met := {}
		for way: Way in next:
			var place := Vector3i(int(way.at.x / 12), int(way.at.y / 12), way.leaps * 2 + int(way.speed > 0))
			if not met.has(place):
				met[place] = true
				ways.append(way)
				if ways.size() >= wide:
					break
	return ways[0].first


## Where to push the stick in the fall.
static func fall(world: Node2D, sees := 0.2) -> Vector2:
	if not world._belt.is_empty() and world._belt[1] > -0.2 and world._belt[2] == 0 and world.belt_y() < world._body().y + 90:
		return Vector2.ZERO if world._belt[0] == "stop" else Vector2(1 if fmod(world.time, 0.5) < 0.25 else -1, 0)
	var best := INF
	var choice := Vector2.ZERO
	for way: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
		var cost: float = absf(world.hero_at.x + way.x * 40 - 240.0) * 0.004
		var spot: Vector2 = world.hero_at
		var speed: Vector2 = world._speed
		for n in 12:
			var after := (n + 1) * 0.08
			# The weight of the one who falls: the stick only slowly gets the better of it.
			speed = speed.lerp(Vector2(way.x, way.y * 0.6) * world.PACE, 1.0 - exp(-0.08 * world.HEAVY))
			spot = (spot + speed * 0.08).clamp(Vector2(20, 82), Vector2(460, 190))
			var body := spot + Vector2(0, -28)
			for thing: Array in world._things:
				var row: Array = world.PIECES[thing[0]]
				var off: Vector2 = (thing[1] - Vector2(0, row[1] * world._rush * after) - body).abs()
				if thing[2] > sees and off.x < row[0].x + 11 and off.y < row[0].y + 18:
					cost += 3.0
			for row: Array in world._rushes:
				if row[2] > sees and world.level(row[2] + after):
					var off: Vector2 = ((row[1] as Vector2) - body).abs()
					if off.x < world.RUSH_SIZE.x + 8 and off.y < world.RUSH_SIZE.y + 8:
						cost += 3.0
			for blow: Array in world._blows:
				if blow[1] < sees or absf(blow[2] - body.x) > (17.0 if blow[0] == "feather" else 74.0):
					continue
				var age: float = blow[1] + after
				if age > 1.0 and age < 1.5 if blow[0] == "gaze" else age > 0.7 and absf(world.feather_y(age) - body.y) < 60:
					cost += 2.0
		if cost < best:
			best = cost
			choice = way
	return choice


static func _follow(world: Node2D, from: Way, push: float, leap: bool, near: Array[int], bumps: Array[int], blows: Array) -> Way:
	var way := Way.new()
	for key: String in ["at", "speed", "drift", "ride", "when", "on", "leaps", "ground", "breaking", "cost", "first"]:
		way.set(key, from.get(key))
	way.broken = from.broken.duplicate()
	way.cost += absf(push) * 0.02 + (0.06 if leap else 0.0)
	var at := way.at
	var home: float = 240.0 if way.ride >= world.length - 90 else world.HOME
	for n in HOLD:
		way.when += STEP
		way.ride = minf(way.ride + world.pace_at(way.ride) * STEP, world.length)
		way.ground -= STEP
		var wanted := push * float(world.PACE)
		if push == 0 and way.on >= 0 and way.ride < world.length:
			wanted = clampf((world.HOME - at.x) * 1.5, -36.0, 36.0)
		way.drift = lerpf(way.drift, wanted, 1.0 - exp(-STEP * (18.0 if way.on >= 0 else 11.0)))
		at.x = clampf(at.x + way.drift * STEP, world.LEFT, world.RIGHT)
		if way.on >= 0:
			var left: float = world.left_of(way.on, way.ride)
			if way.breaking >= 0:
				way.breaking -= STEP
				if way.breaking < 0:
					way.broken.append(way.on)
			if way.on in way.broken or at.x < left - 3 or at.x > left + world.pieces[way.on]["wide"] + 3:
				way.on = -1
			else:
				at.y = world.top_of(way.on, way.when)
				way.ground = world.COYOTE
				way.leaps = 0
		if way.on < 0:
			var before := at.y
			way.speed = minf(way.speed + (world.RISE if way.speed < 0 else world.DROP) * STEP, world.FALL)
			at.y += way.speed * STEP
			if way.speed >= 0:
				for i in near:
					var left: float = world.left_of(i, way.ride)
					if at.x > left - 2 and at.x < left + world.pieces[i]["wide"] + 2 and not i in way.broken:
						var top: float = world.top_of(i, way.when)
						if before <= top + 4 and at.y >= top - 0.5:
							way.on = i
							at.y = top
							way.speed = 0.0
							way.leaps = 0
							way.ground = world.COYOTE
							way.breaking = world.CRACK if world.pieces[i]["way"] == "crack" else -1.0
							break
			if at.y > world.PIT - 2:
				way.at = at
				way.cost += 30.0
				# There is nothing more to be learnt from it.
				way.leaps = 2
				return way
		if leap and n == 0 and (way.ground > 0 or way.leaps < 2):
			way.leaps = 1 if way.ground > 0 else 2
			way.speed = -world.LEAP if way.leaps == 1 else -world.SECOND
			way.ground = 0.0
			way.on = -1
		if n % 2 == 0:
			for blow: Dictionary in blows:
				if world.bites(blow, blow["age"] + way.when - world.time, at):
					way.cost += 1.5
			for i in bumps:
				if absf(at.x - world.left_of(i, way.ride) - world.pieces[i]["at"]) < 17 and at.y > world.top_of(i, way.when) - (20 if world.pieces[i]["bump"] == "thorns" else 34) and not i in way.broken:
					way.cost += 1.5
	way.at = at
	way.cost += absf(at.x - home) * 0.0006 + (0.02 if way.leaps == 2 else 0.0)
	return way
