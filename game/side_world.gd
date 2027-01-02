extends "res://game/flat_world.gd"
## The first of the guard's places: the player's own HUD, broken, torn past over spikes from right
## to left. The hero runs where he is and leaps from piece to piece (twice in the air), the stick
## shifts him a little within the picture, and the guard strikes through the glass from behind.
## The whole way is laid out before it begins, each piece within one leap of the last.

const RISE := 900.0
const DROP := 1380.0
const FALL := 470.0
const LEAP := 318.0
const SECOND := 288.0
## How fast the stick shifts the hero.
const PACE := 128.0
const COYOTE := 0.1
const WISH := 0.15
## Where the spikes begin to bite.
const PIT := 236.0
const HOME := 170.0
const LEFT := 26.0
const RIGHT := 330.0
## The speed of the ride, in pixels a second, at both ends of the way.
const SLOW := 112.0
const FAST := 176.0
const LONG := 2900.0
const KNOWN := 2450.0
const LAST_TOP := 166.0
const CRACK := 0.6
const BREAK := 0.6
const FLIGHT := 0.75
const HAND := Vector2(34, 44)
const ARM_REACH := 215.0
const RAY := 14.0
const BLOCK := 13.0
const BLOCK_WAY := Vector2(120, -230)
const DUST := [Color("5a4a78"), Color("8a6ea8"), Color("e84ca8"), Color("c9b8e8")]
const SPARKS := [Color("ffe9a8"), Color("ff8ad0"), Color("ffffff")]

## Pieces of the HUD: kind, x (in the way, not on the screen), top, wide; way: "still", "crack"
## (falls after a landing), "rise" (up and down), "sink" (gives way under the feet), "doom" (no part
## of the way: he smashes it before anybody comes there), "last"; state: "whole", "crack", "break",
## "gone"; bump: "" or what grows out of it at "at".
var pieces: Array[Dictionary] = []
var ride := 0.0
var length := LONG
var speed := SLOW
## What is coming: kind, age, at (on the screen), hit.
var blows: Array[Dictionary] = []
var _speed := 0.0
var _drift := 0.0
var _ground := 0.0
var _wish := 0.0
var _leaps := 0
var _landed := -9.0
var _leapt := -9.0
var _press := Vector2.ONE
var _turn := 0.0
var _on := -1
var _next := 3.0
var _count := 0
var _guard_hit := -9.0
var _ending := -1.0
var _waited := 0.0
## Thrown up by the spikes: from, piece, off (from its left end), age.
var _flung: Dictionary = {}
var _trail: Array = []


func begin() -> void:
	length = LONG if fresh else KNOWN
	_lay_way()
	hero_at = Vector2(HOME, 24)
	_speed = 160.0
	pose("air")
	Sound.play("voidwind")


# --- the way ---

## Seconds in the air of a single leap that comes down so much higher than it began.
static func airtime(higher: float) -> float:
	var top := LEAP * LEAP / RISE / 2.0
	return LEAP / RISE + sqrt(maxf(top - higher, 0.0) * 2.0 / DROP)


func pace_at(way: float) -> float:
	return minf(lerpf(SLOW, FAST, clampf(way / length, 0.0, 1.0)), maxf((length - way) * 1.1, 45.0))


func _piece(kind: String, x: float, top: float, wide: float, way := "still") -> Dictionary:
	return {"kind": kind, "x": x, "top": top, "wide": wide, "way": way, "state": "whole", "age": 0.0, "bump": "", "at": 0.0, "dip": 0.0, "sunk": 0.0,
		"beat": randf() * TAU, "scar": false}


func _lay_way() -> void:
	pieces.append(_piece("hp", 60, 178, 320))
	var bumps := 0
	while true:
		var last: Dictionary = pieces.back()
		var end: float = last["x"] + last["wide"]
		var done_share := clampf((end - HOME) / length, 0.0, 1.0)
		if end > length + 20:
			break
		var kind: String = ["hp", "mp", "skill", "hp", "attack", "mp", "card"][randi() % 7]
		var wide: float = {"skill": 48.0, "attack": 68.0, "card": 80.0}.get(kind, 0.0)
		var way := "still"
		if done_share > 0.12:
			way = ["crack", "still", "rise", "crack", "sink"][randi() % 5]
		var bump := ""
		if wide == 0:
			wide = 32.0 * (3 + randi() % 3)
			if done_share > 0.08 and randf() < 0.42:
				wide = 32.0 * (6 + randi() % 2)
				bump = ["thorns", "grip"][bumps % 2]
				bumps += 1
				way = "still"
		var top := clampf(last["top"] + randf_range(-40, 46), 122, 204)
		# He swings upwards: what goes up and down is measured at its highest, and left at its lowest.
		var higher: float = last["top"] - top + (14.0 if way == "rise" else 0.0) + (14.0 if last["way"] == "rise" else 0.0) + (12.0 if last["way"] == "sink" else 0.0)
		if higher > 42:
			top += higher - 42
			higher = 42
		var gap := pace_at(end - HOME) * airtime(higher) * randf_range(0.42, 0.68)
		var piece := _piece(kind, end + maxf(gap, 34.0), minf(top, 206.0), wide, way)
		piece["bump"] = bump
		piece["at"] = wide * randf_range(0.5, 0.6)
		pieces.append(piece)
	# The last one waits in the middle of the picture when the ride is out.
	var before: Dictionary = pieces.back()
	before["way"] = "still"
	before["bump"] = ""
	before["top"] = 172.0
	length = before["x"] + before["wide"] + 46.0 - 192.0
	pieces.append(_piece("last", length + 192.0, LAST_TOP, 96, "last"))
	# Pieces above the way that he breaks for the sake of it.
	for i in range(3, pieces.size() - 2, 3):
		var near := pieces[i]
		if near["top"] > 140:
			var doomed := _piece(["skill", "mp", "card", "hp"][randi() % 4], near["x"] - 40.0, near["top"] - randf_range(66, 84), 64, "doom")
			doomed["wide"] = {"skill": 48.0, "card": 80.0}.get(doomed["kind"], 96.0)
			pieces.append(doomed)


func left_of(i: int, way := ride) -> float:
	return pieces[i]["x"] - way


func top_of(i: int, when := time) -> float:
	var piece := pieces[i]
	return piece["top"] + piece["sunk"] + (sin(when * 2.1 + piece["beat"]) * 14.0 if piece["way"] == "rise" else 0.0)


func holds(i: int) -> bool:
	return pieces[i]["state"] in ["whole", "crack"] and pieces[i]["way"] != "doom"


## The piece under the feet, -1 for none.
func under(x: float, y: float, reach := 3.0) -> int:
	for i in pieces.size():
		var left := left_of(i)
		if x > left - 4 and x < left + pieces[i]["wide"] + 4 and holds(i) and absf(y - top_of(i)) <= reach:
			return i
	return -1


## What grows out of a piece, on the screen: half its width, its height; none before it is there.
func bump_box(i: int) -> Rect2:
	var piece := pieces[i]
	if piece["bump"] == "" or not holds(i):
		return Rect2()
	var at := Vector2(left_of(i) + piece["at"], top_of(i))
	return Rect2(at + Vector2(-9, -17), Vector2(18, 20)) if piece["bump"] == "thorns" else Rect2(at + Vector2(-8, -30), Vector2(16, 32))


## Whether a blow of that age hurts a hero with the feet there.
func bites(blow: Dictionary, age: float, feet: Vector2) -> bool:
	var at: Vector2 = blow["at"]
	match blow["kind"]:
		"hand":
			return age > 0.95 and age < 1.2 and absf(feet.x - at.x) < HAND.x and feet.y > at.y - HAND.y and feet.y < at.y + 24
		"arm":
			return age > 0.85 and age < 1.15 and feet.x < ARM_REACH and feet.y > at.y - 7 and feet.y - 30 < at.y + 7
		"ray":
			return age > 0.9 and age < 1.12 and absf(feet.x - at.x) < RAY
		"block":
			var off := (block_at(blow, age) - feet - Vector2(0, -16)).abs()
			return age > 0.45 and age < 1.3 and off.x < BLOCK + 4 and off.y < BLOCK + 13
	return false


func block_at(blow: Dictionary, age: float) -> Vector2:
	return blow["at"] + BLOCK_WAY * (1.0 - (age - 0.45) / 0.85)


# --- step ---

func jump() -> void:
	_wish = WISH


func _live(delta: float) -> void:
	_wish -= delta
	_ground -= delta
	speed = pace_at(ride) if ride < length else 0.0
	ride = minf(ride + speed * delta, length)
	_press = _press.lerp(Vector2.ONE, 1.0 - exp(-delta * 13.0))
	for i in pieces.size():
		_step_piece(i, delta)
	if _flung.is_empty():
		_move(delta)
	else:
		_fly(delta)
	_attack(delta)
	_trail.push_front(hero_at)
	if _trail.size() > 8:
		_trail.pop_back()
	if ride >= length:
		_step_end(delta)


func _step_piece(i: int, delta: float) -> void:
	var piece := pieces[i]
	piece["age"] += delta
	piece["dip"] = move_toward(piece["dip"], 0.0, delta * 26.0)
	var left := left_of(i)
	match piece["state"]:
		"whole":
			if piece["way"] == "sink" and _on == i:
				piece["sunk"] = minf(piece["sunk"] + 22.0 * delta, 12.0)
			if piece["way"] == "doom" and left < 330:
				piece["state"] = "break"
				piece["age"] = 0.0
				var middle := Vector2(left + piece["wide"] / 2.0, piece["top"] + 8)
				blows.append({"kind": "smash", "age": 0.95, "at": middle, "hit": true})
				_strike(middle)
				strew(18, middle, Vector2(-speed, -60), 190.0, DUST)
			# Splinters are torn off the front of it.
			if left < WIDTH + spare and randf() < delta * 2.2:
				strew(1, Vector2(left + randf() * piece["wide"], piece["top"] + 18), Vector2(-20, 20), 20.0, DUST)
		"crack":
			if piece["age"] > CRACK:
				piece["state"] = "break"
				piece["age"] = 0.0
				Sound.play("rockfall")
				strew(12, Vector2(left + piece["wide"] / 2.0, piece["top"] + 10), Vector2(-speed * 0.6, -20), 130.0, DUST)
		"break":
			if piece["age"] > BREAK:
				piece["state"] = "gone"


func _strike(at: Vector2) -> void:
	_guard_hit = time
	quake(0.22, 3.0)
	Sound.play("guardslam")
	strew(10, at, Vector2(0, -80), 160.0, SPARKS)


func _move(delta: float) -> void:
	var wanted := clampf(stick.x * 1.4, -1.0, 1.0) * PACE if absf(stick.x) > 0.2 else 0.0
	if wanted == 0 and _on >= 0 and ride < length:
		# Whoever lets go is carried back to the middle of things, slowly.
		wanted = clampf((HOME - hero_at.x) * 1.5, -36.0, 36.0)
	_drift = lerpf(_drift, wanted, 1.0 - exp(-delta * (18.0 if _on >= 0 else 11.0)))
	hero_at.x = clampf(hero_at.x + _drift * delta, LEFT, RIGHT)
	if _ending >= 0 and _ending < 2.4:
		# There is nowhere left to go.
		hero_at.x = clampf(hero_at.x, 198.0, 282.0)
	var before := hero_at.y
	var was := _on
	if _on >= 0 and holds(_on) and hero_at.x > left_of(_on) - 4 and hero_at.x < left_of(_on) + pieces[_on]["wide"] + 4:
		hero_at.y = top_of(_on)
		_ground = COYOTE
		_leaps = 0
	else:
		_on = -1
		_speed = minf(_speed + (RISE if _speed < 0 else DROP) * delta, FALL)
		hero_at.y += _speed * delta
		if _speed >= 0:
			for i in pieces.size():
				var top := top_of(i)
				if before <= top + 4.0 and hero_at.y >= top - 0.5 and holds(i) and hero_at.x > left_of(i) - 4 and hero_at.x < left_of(i) + pieces[i]["wide"] + 4:
					_land(i)
					break
	if _wish > 0:
		_try_leap(was)
	if _on >= 0:
		if time - _landed > 0.16:
			pose("side-idle" if ride >= length and absf(_drift) < 20 else "side-run")
		facing = 1.0 if ride < length or absf(_drift) < 20 else signf(_drift)
		if ride < length and randf() < delta * 26.0:
			strew(1, hero_at + Vector2(-4, 0), Vector2(-speed * 0.8, -50), 26.0, SPARKS if randf() < 0.4 else DUST)
	elif _speed > 30 and _leaps < 2:
		pose("air")
	_turn = lerpf(_turn, 0.0 if _on >= 0 else clampf(_speed * 0.0005, -0.14, 0.2), minf(delta * 12.0, 1.0)) if time - _leapt > 0.34 or _leaps < 2 else (time - _leapt) / 0.34 * TAU
	if hero_at.y > PIT and _ending < 0:
		_spiked()


func _land(i: int) -> void:
	var weight := clampf(_speed / FALL, 0.2, 1.0)
	_on = i
	hero_at.y = top_of(i)
	_speed = 0.0
	_ground = COYOTE
	_leaps = 0
	_landed = time
	_turn = 0.0
	_press = Vector2(1.0 + 0.34 * weight, 1.0 - 0.34 * weight)
	pieces[i]["dip"] = 5.0 * weight
	pose("land")
	Sound.play("land")
	quake(0.1, 1.0 + 1.6 * weight)
	strew(int(10 * weight), hero_at, Vector2(-speed * 0.5, -50), 80.0, DUST)
	if pieces[i]["way"] == "crack" and pieces[i]["state"] == "whole":
		pieces[i]["state"] = "crack"
		pieces[i]["age"] = 0.0
		Sound.play("snap")


func _try_leap(was: int) -> void:
	if _ground > 0:
		_ground = 0.0
		if was >= 0:
			pieces[was]["dip"] = 4.0
		_leaps = 1
		_speed = -LEAP
		strew(7, hero_at, Vector2(-speed * 0.7, -20), 60.0, DUST)
		Sound.play("jump")
	elif _leaps < 2:
		# Almost down: the leap waits for the landing instead of being spent in the air.
		if _speed > 0:
			for i in pieces.size():
				var gap := top_of(i) - hero_at.y
				if gap > 0 and gap < minf(_speed * _wish, 30.0) and holds(i) and hero_at.x > left_of(i) and hero_at.x < left_of(i) + pieces[i]["wide"]:
					return
		_leaps = 2
		_speed = -SECOND
		strew(12, hero_at, Vector2(0, 60), 90.0, SPARKS)
		Sound.play("jump")
	else:
		return
	_on = -1
	_wish = 0.0
	_leapt = time
	_press = Vector2(0.72, 1.3)
	pose("jump")


## The spikes throw the hero up again, onto a piece that will be there by then.
func _spiked() -> void:
	hurt(0.9)
	quake(0.35, 5.0)
	strew(16, Vector2(hero_at.x, PIT - 4), Vector2(0, -220), 120.0, SPARKS)
	var then := minf(ride + pace_at(ride) * FLIGHT, length)
	var best := -1
	var place := 0.0
	for i in pieces.size():
		if pieces[i]["way"] == "doom" or pieces[i]["state"] != "whole" or pieces[i]["bump"] != "":
			continue
		var from := maxf(left_of(i, then) + 10.0, 60.0)
		var to := minf(left_of(i, then) + pieces[i]["wide"] - 26.0, 290.0)
		if to < from:
			continue
		var x := clampf(hero_at.x, from, to)
		if best < 0 or absf(x - hero_at.x) < absf(place - hero_at.x):
			best = i
			place = x
	if best < 0:
		pieces.append(_piece("mp", then + hero_at.x - 40.0, 172.0, 128.0))
		best = pieces.size() - 1
		place = hero_at.x
	_flung = {"from": hero_at, "piece": best, "off": place - left_of(best, then), "age": 0.0}
	_on = -1
	pose("fall-hit")


func _fly(delta: float) -> void:
	_flung["age"] += delta
	var share := minf(_flung["age"] / FLIGHT, 1.0)
	var i: int = _flung["piece"]
	var to := Vector2(left_of(i, minf(ride + pace_at(ride) * (FLIGHT - _flung["age"]), length)) + _flung["off"], top_of(i))
	hero_at = (_flung["from"] as Vector2).lerp(to, share) + Vector2(0, -96.0 * 4.0 * share * (1.0 - share))
	_turn = share * TAU
	if share >= 1.0:
		_flung = {}
		_speed = 300.0
		_drift = 0.0
		hero_at.x = clampf(hero_at.x, LEFT, RIGHT)
		_land(i)


func _attack(delta: float) -> void:
	_next -= delta
	if _next <= 0 and ride < length - 420.0 and _on >= 0 and _free_ahead():
		_count += 1
		var on := under(hero_at.x, hero_at.y, 70.0)
		var floor_y := top_of(on) if on >= 0 else 176.0
		match _count % 6:
			1, 4:
				blows.append({"kind": "block", "age": 0.0, "at": Vector2(hero_at.x + 4, floor_y - 12), "hit": false})
			2:
				blows.append({"kind": "hand", "age": 0.0, "at": Vector2(hero_at.x, floor_y), "hit": false})
			3:
				blows.append({"kind": "arm", "age": 0.0, "at": Vector2(ARM_REACH, floor_y - 11), "hit": false})
			5:
				for n in 3:
					blows.append({"kind": "ray", "age": -0.3 * n, "at": Vector2(hero_at.x + 66 - n * 62, 0), "hit": false})
			0:
				for n in 2:
					blows.append({"kind": "block", "age": -0.45 * n, "at": Vector2(hero_at.x + 4 + n * 44, floor_y - 12), "hit": false})
		_next = lerpf(2.3, 1.45, ride / length)
	for blow: Dictionary in blows.duplicate():
		blow["age"] += delta
		var age: float = blow["age"]
		if _flung.is_empty() and bites(blow, age, hero_at) and hurt(0.8):
			_speed = minf(_speed, -120.0) if _on < 0 else _speed
		if not blow["hit"] and age > {"hand": 0.95, "arm": 0.85, "ray": 0.9, "block": 1.3}[blow["kind"]]:
			blow["hit"] = true
			_struck(blow)
		if age > {"hand": 1.9, "arm": 1.7, "ray": 1.35, "block": 1.3, "smash": 1.9}[blow["kind"]]:
			blows.erase(blow)
	if _flung.is_empty():
		for i in pieces.size():
			if pieces[i]["bump"] != "" and bump_box(i).intersects(Rect2(hero_at + Vector2(-5, -26), Vector2(10, 26))) and hurt(0.7):
				_press = Vector2(0.8, 1.2)
				_speed = -200.0
				_on = -1


## One thing at a time: no blow is announced while something that grows out of a piece is near.
func _free_ahead() -> bool:
	for i in pieces.size():
		var box := bump_box(i)
		if box.size.x > 0 and box.position.x > hero_at.x - 20 and box.position.x < hero_at.x + 175:
			return false
	return true


func _struck(blow: Dictionary) -> void:
	var at: Vector2 = blow["at"]
	match blow["kind"]:
		"hand":
			_strike(at)
			var on := under(at.x, at.y, 26.0)
			if on >= 0:
				pieces[on]["scar"] = true
				pieces[on]["dip"] = 7.0
		"arm":
			quake(0.15, 2.0)
			Sound.play("bonehand")
		"ray":
			quake(0.08, 1.5)
			Sound.play("magic")
		"block":
			quake(0.15, 2.0)
			Sound.play("rockfall")
			strew(16, at, Vector2(-speed, -70), 150.0, DUST)


# --- the last piece ---

func _step_end(delta: float) -> void:
	var last := pieces.size() - 1
	for i in pieces.size():
		if pieces[i]["way"] == "last":
			last = i
	if _ending < 0:
		_waited += delta
		if _on == last or _waited > 2.6 and _flung.is_empty():
			_ending = 0.0
			quake(0.5, 5.0)
			Sound.play("guardslam")
			_guard_hit = time
			for i in pieces.size():
				if i != last and pieces[i]["state"] in ["whole", "crack"]:
					pieces[i]["state"] = "break"
					pieces[i]["age"] = 0.0
					strew(8, Vector2(left_of(i) + pieces[i]["wide"] / 2.0, pieces[i]["top"] + 8), Vector2.ZERO, 150.0, DUST)
			if _on != last:
				_flung = {"from": hero_at, "piece": last, "off": 48.0, "age": 0.0}
		return
	var before := _ending
	_ending += delta
	# Two blows shake it, the third goes through.
	for when: float in [0.9, 1.6]:
		if before < when and _ending >= when:
			_guard_hit = time - 0.35
			quake(0.3, 4.0 + when * 2.0)
			_still = 0.05
			pieces[last]["dip"] = 9.0
			Sound.play("guardstrike")
			strew(16, Vector2(240, LAST_TOP + 14), Vector2(0, -60), 170.0, SPARKS)
	if before < 2.4 and _ending >= 2.4:
		pieces[last]["state"] = "gone"
		_still = 0.16
		quake(0.6, 8.0)
		Sound.play("riftbreak")
		strew(50, Vector2(240, LAST_TOP + 12), Vector2(0, -80), 260.0, DUST + SPARKS)
		_on = -1
		_leaps = 2
		_speed = -150.0
		pose("fall-hit")
	if _ending > 3.0:
		done = true


# --- drawing ---

func _draw() -> void:
	var share := ride / length
	var gone := clampf(_ending - 0.2, 0.0, 9.0) if _ending >= 0 else 0.0
	tile("bg-ui-void", 0, ride * 0.06 + time * 4.0)
	_draw_far(share)
	_draw_guard(share)
	frame_of("bg-ui-cracks", clampi(int(share * 3.0), 0, 2), Vector2(240, 135), Color(1, 1, 1, 0.55))
	tile("bg-ui-debris-near", now("bg-ui-debris-near", time), ride * 0.55)
	_draw_lines()
	for i in pieces.size():
		if left_of(i) < WIDTH + spare + 40 and left_of(i) > -spare - 260:
			_draw_piece(i)
	tile("room-ui-spikes", now("room-ui-spikes", time), ride, Color.WHITE, HEIGHT - 42.0 + gone * gone * 60.0)
	for blow: Dictionary in blows:
		if blow["kind"] in ["ray", "hand", "smash"]:
			_draw_blow(blow)
	if _leaps == 2 and time - _leapt < 0.3:
		for n in range(6, 0, -2):
			if n < _trail.size():
				var at := hero_at
				hero_at = _trail[n]
				modulate_hero(Color(1.0, 0.5, 0.85, 0.32 - n * 0.04))
				hero_at = at
	draw_hero(4.0 / 3.0, _press, _turn)
	if time - _landed < 0.3:
		frame_of("fx-plat-dust", mini(int((time - _landed) * 20.0), 5), hero_at + Vector2(-10, -10))
	for blow: Dictionary in blows:
		if blow["kind"] in ["arm", "block"]:
			_draw_blow(blow)
	draw_bits()
	# A second row of spikes, nearer to the eye and in the dark.
	_draw_near_spikes(gone)


func modulate_hero(tint: Color) -> void:
	var hero: Node2D = run.hero()
	var picture := SpriteLibrary.frame(Skins.strip(hero.id, "air"), 0)
	draw_set_transform(hero_at + Vector2(0, -29), 0.0, Vector2.ONE * 4.0 / 3.0)
	draw_texture(picture, -picture.get_size() / 2.0, tint)
	draw_set_transform(Vector2.ZERO)


## He hangs behind the glass, comes nearer all the way and leans after each blow.
func _draw_guard(share: float) -> void:
	var hit := time - _guard_hit
	var near := 1.0 + 0.32 * share + (0.1 * sin(minf(hit, 1.0) * PI) if hit < 1.0 else 0.0)
	var at := Vector2(262.0 + sin(time * 0.7) * 16.0 - (hero_at.x - HOME) * 0.1, 138.0 + sin(time * 1.1) * 5.0 + share * 16.0)
	if hit < 1.0:
		frame_of("bg-ui-guard-hit", mini(int(hit * 10.0), 9), at, Color(0.82, 0.78, 0.88), near)
	else:
		frame_of("bg-ui-guard-idle", now("bg-ui-guard-idle", time), at, Color(0.82, 0.78, 0.88), near)


## Shapes of a HUD long lost, far behind.
func _draw_far(_share: float) -> void:
	var wide := WIDTH + spare * 2 + 160.0
	for i in 7:
		var x := fposmod(i * 131.0 - ride * (0.2 + 0.05 * (i % 3)), wide) - spare - 80.0
		var y := 40.0 + fposmod(i * 67.0, 150.0) + sin(time * 0.6 + i) * 5.0
		var sprite: String = ["plat-card", "plat-attack", "plat-hp-mid", "plat-skill", "plat-mp-mid", "plat-card", "plat-skill"][i]
		frame_of(sprite, 0, Vector2(x, y), Color(0.26, 0.2, 0.4), 0.55 + 0.12 * (i % 3), sin(time * 0.3 + i * 2.0) * 0.5)


func _draw_lines() -> void:
	var wide := WIDTH + spare * 2 + 160.0
	var quick := speed / 130.0
	for i in 34:
		var y := fposmod(i * 83.7, 214.0) + 6.0
		var x := fposmod(i * 197.3 - ride * (1.7 + (i % 5) * 0.45), wide) - spare - 80.0
		var long := (18.0 + (i % 4) * 16.0) * quick
		draw_rect(Rect2(round(x), round(y), long, 1), Color(0.78, 0.66, 1.0, 0.16 + 0.07 * (i % 4)) if i % 5 else Color(1.0, 0.4, 0.75, 0.45))


func _draw_near_spikes(gone: float) -> void:
	var wide := 144.0
	var x := -spare - fposmod(ride * 1.7, wide)
	var picture := SpriteLibrary.frame("room-ui-spikes", 0)
	while x < WIDTH + spare:
		draw_texture_rect(picture, Rect2(x, HEIGHT - 22.0 + gone * gone * 80.0, wide, 72), false, Color(0.16, 0.1, 0.24))
		x += wide


func _draw_piece(i: int) -> void:
	var piece := pieces[i]
	var state: String = piece["state"]
	var age: float = piece["age"]
	var left := left_of(i)
	if state == "gone":
		if piece["way"] == "last" and _ending < 2.75:
			frame_of("plat-last", 11 + mini(int((_ending - 2.4) * 9.0), 2), Vector2(left + 48.0, LAST_TOP + 34.0))
		return
	var top: float = top_of(i) + piece["dip"]
	if piece["way"] == "last":
		var frame := clampi(int(_ending / 2.4 * 10.0), 0, 10) if _ending >= 0 else 0
		if state == "whole":
			frame_of("plat-last", frame, Vector2(left + 48.0, LAST_TOP + 34.0 + piece["dip"]))
		return
	if state == "break":
		top += age * age * 240.0
	if piece["way"] == "rise":
		# Two rails of light show that it moves up and down.
		for n in 2:
			for y in range(-20, 24, 6):
				draw_rect(Rect2(left + 8 + n * (piece["wide"] - 18), piece["top"] + 6 + y, 2, 3), Color(0.45, 0.9, 1.0, 0.5))
	if piece["kind"] in ["hp", "mp"]:
		var count := int(piece["wide"] / 32.0)
		for n in count:
			var part: String = "plat-%s-%s" % [piece["kind"], "left" if n == 0 else "right" if n == count - 1 else "mid"]
			_draw_part(part, piece, Vector2(left + 16 + n * 32, top + 9.5), n)
	else:
		var half: float = {"attack": 32.5, "skill": 23.0, "card": 46.0}[piece["kind"]]
		_draw_part("plat-" + piece["kind"], piece, Vector2(left + piece["wide"] / 2.0, top + half), 0)
	if piece["bump"] != "" and state != "break":
		_draw_bump(piece, Vector2(left + piece["at"], top))


func _draw_part(sprite: String, piece: Dictionary, at: Vector2, n: int) -> void:
	var age: float = piece["age"]
	match piece["state"]:
		"crack":
			frame_of(sprite + "-crack", mini(int(age / CRACK * 6.0), 5), at + Vector2(randf_range(-1, 1), randf_range(0, 1)))
		"break":
			frame_of(sprite + "-break", mini(int(age / BREAK * 8.0), 7), at + Vector2(0, 7), Color.WHITE, 1.0, age * (0.4 if n % 2 else -0.5))
		_:
			if piece["scar"] or piece["way"] == "crack":
				# Already full of cracks: this one will not hold.
				frame_of(sprite + "-crack", 4 if piece["scar"] else 2, at)
			else:
				frame_of(sprite, 0, at)


func _draw_bump(piece: Dictionary, at: Vector2) -> void:
	if piece["bump"] == "thorns":
		piece_of("room-ui-spikes", now("room-ui-spikes", time), Rect2(4, 0, 27, 32), at + Vector2(0, -8))
		return
	var frame := 7 + int(time * 8.0) % 2
	if at.x > 330:
		# It breaks out as it comes nearer.
		frame = clampi(int((480.0 - at.x) / 150.0 * 7.0), 0, 7)
	frame_of("fx-hands-floor", frame, at + Vector2(0, -20), Color.WHITE, 0.62)


func _draw_blow(blow: Dictionary) -> void:
	var age: float = blow["age"]
	var at: Vector2 = blow["at"]
	if age < 0:
		return
	match blow["kind"]:
		"hand", "smash":
			var middle := at + Vector2(0, -36)
			if age < 0.95:
				frame_of("fx-ui-hand-tell", mini(int(age / 0.95 * 4.0), 3), middle)
			elif age < 1.2:
				frame_of("fx-ui-hand-hit", mini(int((age - 0.95) * 12.0), 2), middle)
			elif age < 1.5:
				frame_of("fx-ui-hand-hold", int((age - 1.2) * 8.0) % 4, middle)
			else:
				frame_of("fx-ui-hand-out", mini(int((age - 1.5) * 10.0), 3), middle)
		"arm":
			var frame := int(age / 0.85 * 4.0) if age < 0.85 else mini(4 + int((age - 0.85) * 9.0), 9)
			frame_of("fx-hands-wall", frame, at + Vector2(-72.0 * 1.55, 0), Color.WHITE, 1.55)
		"ray":
			var frame := int(age / 0.9 * 3.0) if age < 0.9 else mini(3 + int((age - 0.9) * 12.0), 7)
			frame_of("fx-pillar", frame, Vector2(at.x, 140.0))
			if frame > 2:
				frame_of("fx-pillar", frame, Vector2(at.x, 14.0))
			elif age < 0.9:
				# The ring lies among the spikes: a thread of light shows the rest of the way.
				for y in range(0, 206, 12):
					draw_rect(Rect2(at.x - 1, y + fmod(age * 40.0, 12.0), 2, 5), Color(0.45, 0.9, 1.0, 0.3 + 0.5 * age))
		"block":
			var way := BLOCK_WAY.normalized()
			for n in range(0, 9):
				var spot := at + way * (22.0 + n * 22.0 - fmod(age * 50.0, 22.0))
				if age < 1.1 and int(age * 14.0) % 3 != 2:
					draw_line(spot + way.rotated(0.7) * 5.0, spot, Color(1.0, 0.35, 0.7, 0.8), 1.0)
					draw_line(spot + way.rotated(-0.7) * 5.0, spot, Color(1.0, 0.35, 0.7, 0.8), 1.0)
			if age > 0.45:
				frame_of("fall-block-1", now("fall-block-1", age), block_at(blow, age), Color.WHITE, 1.0, age * 7.0)
