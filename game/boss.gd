extends "res://game/enemy.gd"
## Mini-boss and boss: warns with a flash, then uses the next move listed in data/bosses.csv.

signal roared(boss: Node2D)
signal slam(sprite: String, where: Vector2, reach: float)
## A piece of the boss's strength has been knocked out of it.
signal shed(boss: Node2D)
## A warning to lay on the floor: the properties of game/telegraph.gd.
signal tell(shape: Dictionary)
## The boss has moved on to its next phase.
signal phased(boss: Node2D, phase: int)

## How much larger than its sprite a boss is drawn, and how much wider it is to hit.
const SIZE := 1.35
const GIRTH := 1.25
## Where the sprite stands on the floor.
var ground := 0.0
const WARNING := 0.6
const RAGE_WARNING := 0.45
## Seconds between attacks, when the boss can be hurt and nothing new flies.
const REST := 0.65
const RAGE_REST := 0.4
## Damage a second that counts in full is this share of the health: no gun melts a boss.
const CAP_SHARE := {"boss": 1.0 / 45.0, "mini": 1.0 / 25.0}
## What is left of the damage above the cap.
const OVER_CAP := 0.2
## A big boss changes under this share of health, and again when it is enraged.
const SECOND_PHASE := 0.66
## The time a boss takes to change, shielded.
const PHASE_PAUSE := 1.2
const PULL_TIME := 1.1
const PULL_SPEED := 55.0
const LEAP_TIME := 0.75
const LEAP_HEIGHT := 40.0
const HOP_TIME := 0.6
## The knight's lunge is longer and faster than a plain rush.
const LUNGE_SPEED := 330.0
const Signatures := preload("res://game/signatures.gd")
const PUSH_SPEED := 60.0
## Seconds between the blows the room itself deals in a later phase.
const AMBIENT := {"bear": 2.2, "lich": 6.0}
const DASH_PAUSE := 0.3
## Share of the health taken off for every orb of energy it sheds.
const SHED_SHARE := {"boss": 0.035, "mini": 0.09}

var max_hp: float
var title: String
var _boss: Dictionary
var _moves: PackedStringArray
var phase := 1
## Pieces of it still standing (game/part.gd); while there are any, blows glance off.
var parts := 0
## Seconds the hero may stay this close before it is thrown back with a burst.
const HUG_TIME := 2.2
const HUG_REACH := 34.0
var _hugged := 0.0
const PART_ARMOR := 0.05
var _pulling := 0.0
var _leaping := 0.0
var _leap_from := Vector2.ZERO
var _leap_to := Vector2.ZERO
var _leap_time := LEAP_TIME
var _ambient := 0.0
var _blows := 0
var _pushing := 0.0
## Shapes that are due a moment after their warning: [delay, shape, phase].
var _later: Array = []
## Tells how many others are fighting beside the boss; set by the run.
var crowd := Callable()
var _aimed_lunge := Vector2.RIGHT
var _chain_from := Vector2.ZERO
var _chain_step := Vector2.ZERO
var _attack := 0
var _pose := "shoot"
var _roared := false
var _roar_left := 0.0
var _hit_left := 0.0
var _health := 0.0
## Share of health below which it is enraged.
var rage_at := 0.35
## Steps of the attack in progress: [delay after the one before, what, number].
var _waves: Array = []
## Only the great casts raise the shield; the rest of the time a boss can be struck.
const SHIELDED: Array[String] = ["wave", "rain", "pull", "summon"]
var _shielding := false
var _wave_wait := 0.0
var _enraged_attack := false
var _cap := 0.0
## Health taken off since the last orb.
var _unshed := 0.0
## Seconds the body still shows its own blow into the ground.
var _slam_left := 0.0
## Full-strength damage still allowed; refills by _cap a second.
var _budget := 0.0
## The bubble over the boss while it cannot be hurt.
var _shield := Node2D.new()


func setup_boss(kind: String, health: float, damage_scale: float) -> void:
	id = kind
	_boss = Data.bosses[kind]
	is_boss = true
	health *= float(_boss["toughness"])
	max_hp = health
	hp = health
	cost = int(_boss["cost"])
	title = _boss["title"]
	damage = _boss["damage"] * damage_scale
	speed = _boss["speed"]
	radius = _boss["radius"] * GIRTH
	_moves = String(_boss["moves"]).split("|")
	_timer = 1.5
	_cap = health * CAP_SHARE[_boss["kind"]]
	_budget = _cap
	var animations := {}
	for column: String in ["idle", "move", "attack", "shoot", "roar", "rage_idle", "rage_move", "rage_attack", "ult", "hit"]:
		if _boss[column] != "":
			animations[column] = _boss[column]
	# The enraged lich has a blow of its own.
	if id == "lich":
		animations["slam"] = "boss-lich-rslam"
	build(animations, -radius)
	# Larger than the pack draws them, with the feet left where they stood.
	var tall: float = SpriteLibrary.entry(_boss["idle"])["height"]
	_sprite.scale = Vector2.ONE * SIZE
	ground = -radius / GIRTH - tall * (SIZE - 1.0) / 2
	_sprite.position.y = ground
	_status_icon.position.y -= tall * (SIZE - 1.0)
	_shield.position.y = -radius * 1.3
	_shield.visible = false
	_shield.draw.connect(_draw_shield)
	add_child(_shield)


## True while a great attack plays out: nothing hurts the boss then.
func guarded() -> bool:
	return hp > 0 and _shielding and not _waves.is_empty()


func hit(amount: float, push: Vector2) -> bool:
	if guarded():
		return false
	if parts > 0:
		amount *= PART_ARMOR
	var full := minf(amount, _budget)
	_budget -= full
	var before := hp
	var result: bool = super(full + (amount - full) * OVER_CAP, push)
	_unshed += before - maxf(hp, 0.0)
	var piece: float = max_hp * SHED_SHARE[_boss["kind"]]
	while _unshed >= piece and hp > 0:
		_unshed -= piece
		shed.emit(self)
	return result


func step(delta: float, hero: Node2D) -> void:
	if not _wake(delta):
		return
	_budget = minf(_budget + _cap * delta, _cap)
	var before := hp
	var pace := _step_status(delta)
	if guarded():
		hp = before
	delta *= pace
	var enraged := hp < max_hp * rage_at
	var attacking := not _waves.is_empty()
	if attacking:
		_step_waves(delta, hero)
	else:
		_timer -= delta
	var warning := not attacking and _timer < (RAGE_WARNING if enraged else WARNING)
	if _flash <= 0 and warning and fmod(_timer, 0.2) > 0.1:
		_sprite.modulate = Color(1.8, 1.2, 0.6)
	elif guarded() and _flash <= 0:
		_sprite.modulate = Color(0.65, 0.8, 1.6)
	if _charge_left > 0:
		_charge_left -= delta
		velocity = _charge
	elif warning or attacking or not hero.is_alive():
		velocity = Vector2.ZERO
	else:
		var toward: Vector2 = position.direction_to(hero.position) if not room or room.walks(position, hero.position) else room.way(position, hero.position)
		velocity = toward * speed * (1.5 if enraged else 1.0)
	velocity *= pace
	_drag_and_leap(delta, hero)
	_room_blows(delta, hero)
	_sprite.flip_h = hero.position.x < position.x
	move_and_slide()
	_roar_left -= delta
	if enraged and not _roared:
		_roared = true
		_roar_left = 0.9
		roared.emit(self)
		Sound.play("roar")
	var wanted := "attack" if _charge_left > 0 else _pose if warning or attacking else "move"
	_hit_left -= delta
	if hp < _health and _sprite.sprite_frames.has_animation("hit"):
		_hit_left = 0.12
	_health = hp
	if _hit_left > 0 and not warning and not attacking:
		wanted = "hit"
	if _roar_left > 0:
		wanted = "roar"
	elif enraged:
		wanted = {"attack": "rage_attack", "shoot": "ult", "move": "rage_move"}.get(wanted, wanted)
	_slam_left -= delta
	if _slam_left > 0:
		wanted = "slam"
	if not _sprite.sprite_frames.has_animation(wanted):
		wanted = "idle"
	_sprite.play(wanted)
	queue_redraw()
	_shield.visible = guarded()
	_shield.queue_redraw()
	_shake_off(delta, hero)
	if pace > 0 and _leaping <= 0 and position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage, called())
	if not attacking and _timer <= 0 and hero.is_alive():
		if not _change_phase(enraged):
			_act(hero, enraged)


## Whoever keeps circling close gets a burst under the feet of the boss.
func _shake_off(delta: float, hero: Node2D) -> void:
	var near: bool = hero.is_alive() and position.distance_to(hero.position) < radius + HUG_REACH
	_hugged = maxf(_hugged + (delta if near else -delta), 0.0)
	if _hugged >= HUG_TIME and _waves.is_empty():
		_hugged = 0.0
		tell.emit({"kind": "circle", "position": position, "radius": radius + HUG_REACH, "fill": 0.7, "damage": damage})


## Moves on when the health has run low enough; true when it did.
func _change_phase(enraged: bool) -> bool:
	if _boss["kind"] != "boss":
		return false
	var due := 3 if enraged else 2 if hp < max_hp * SECOND_PHASE else 1
	if due <= phase:
		return false
	phase = due
	var moves: String = _boss["moves%d" % phase]
	if moves != "":
		_moves = moves.split("|")
	_attack = 0
	_shielding = true
	_waves = [[PHASE_PAUSE, "rest", 0]]
	_wave_wait = PHASE_PAUSE
	_enraged_attack = enraged
	_roar_left = 0.9
	Sound.play("roar")
	phased.emit(self, phase)
	_later.clear()
	_lay_arena()
	return true


## What stays on the floor for the rest of the phase. The floor was cleared just before.
func _lay_arena() -> void:
	_ambient = PHASE_PAUSE
	var centre := Vector2(240, 135)
	match _boss["id"]:
		"slime":
			for offset: Vector2 in [Vector2(-110, -50), Vector2(110, -50), Vector2(-110, 50), Vector2(110, 50)]:
				tell.emit({"kind": "puddle", "position": centre + offset, "radius": 30.0, "fill": INF})
		"knight":
			for i in phase:
				tell.emit({"kind": "disc", "position": centre, "radius": 90.0, "turn": TAU * i / phase, "damage": damage * 0.6})
	Signatures.arena(self)


## Falling rocks and closing darkness, on their own clock, between and during attacks.
func _room_blows(delta: float, hero: Node2D) -> void:
	var every: float = AMBIENT.get(_boss["id"], Signatures.AMBIENT.get(_boss["id"], 0.0))
	if phase < 2 or every == 0 or not hero.is_alive():
		return
	_ambient -= delta
	if _ambient > 0:
		return
	_ambient = every
	if Signatures.AMBIENT.has(_boss["id"]):
		Signatures.ambient(self, hero)
	elif _boss["id"] == "bear":
		var at: Vector2 = hero.position + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 50.0)
		tell.emit({"kind": "circle", "position": at, "radius": 22.0, "fill": 1.0, "damage": damage * 0.6})
	else:
		tell.emit({"kind": "ring", "position": position, "radius": 260.0, "inner": 70.0, "fill": 1.6, "damage": damage * 0.8})


## The pull on the hero and the boss's own flight, both of which last over many frames.
func _drag_and_leap(delta: float, hero: Node2D) -> void:
	if _pulling > 0:
		_pulling -= delta
		if hero.is_alive():
			hero.drag = hero.position.direction_to(position) * PULL_SPEED
	if _pushing > 0:
		_pushing -= delta
		if hero.is_alive():
			hero.drag = position.direction_to(hero.position) * PUSH_SPEED
	for item: Array in _later.duplicate():
		item[0] -= delta
		if item[0] <= 0:
			_later.erase(item)
			tell.emit(item[1])
	if _leaping > 0:
		_leaping -= delta
		var done := clampf(1.0 - _leaping / _leap_time, 0.0, 1.0)
		velocity = Vector2.ZERO
		position = _leap_from.lerp(_leap_to, done)
		_sprite.position.y = ground - sin(PI * done) * LEAP_HEIGHT


func _draw_shield() -> void:
	var size: float = SpriteLibrary.entry(_boss["idle"])["width"] * 0.55
	var picture := SpriteLibrary.frame("fx-boss-shield", int(Time.get_ticks_msec() / 100) % 6)
	_shield.draw_texture_rect(picture, Rect2(-Vector2(size, size), Vector2(size, size) * 2), false, Color(1, 1, 1, 0.55))


func called() -> String:
	return title


## Queues the steps of the next move.
func _act(hero: Node2D, enraged: bool) -> void:
	var move := _moves[_attack % _moves.size()]
	_attack += 1
	_enraged_attack = enraged
	_shielding = move in SHIELDED
	_pose = "move" if move == "hops" else "shoot" if move in ["ring", "aimed", "rain", "wave", "roots", "chain"] or move in Signatures.CASTING else "attack"
	# The lich raises a spike under the hero, and slams the ground when enraged.
	if _boss["id"] == "lich":
		slam.emit("boss-lich-spike", position if enraged else hero.position, radius + 30.0 if enraged else 12.0)
		if enraged:
			_slam_left = 0.8
	Signatures.queue(self, move, enraged)
	match move:
		"ring":
			for i in (4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.34, "ring", i])
		"aimed":
			for i in (5 if enraged else 4):
				_waves.append([0.15 if i == 0 else 0.24, "aimed", i])
		"charge":
			for i in (3 if enraged else 2):
				_waves.append([0.05 if i == 0 else CHARGE_TIME + 0.1, "aim", i])
				_waves.append([DASH_PAUSE, "dash", i])
			_waves.append([CHARGE_TIME + 0.1, "ring", 0])
		"summon":
			_waves.append([0.2, "summon", 0])
			for i in (3 if enraged else 2):
				_waves.append([0.35, "aimed", i])
		"rain":
			for i in (7 if enraged else 5):
				_waves.append([0.15 if i == 0 else 0.28, "rain", i])
			_waves.append([0.8, "wait", 0])
		"wave":
			for i in (3 if enraged else 2):
				_waves.append([0.2 if i == 0 else 0.6, "wave", i])
			_waves.append([0.9, "wait", 0])
		"paws":
			for i in (4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.6, "paw", i])
			_waves.append([0.6, "wait", 0])
		"roots":
			for i in (3 if enraged else 2):
				_waves.append([0.15 if i == 0 else 0.7, "root", i])
			_waves.append([0.8, "wait", 0])
		"hops":
			for i in (4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.2, "hop", i])
				_waves.append([HOP_TIME, "land", i])
		"lunge":
			for i in (3 if enraged else 2):
				_waves.append([0.15 if i == 0 else 0.3, "sight", i])
				_waves.append([0.55, "thrust", i])
				_waves.append([CHARGE_TIME, "spin", i])
				_waves.append([0.5, "wait", i])
		"chain":
			for side in (2 if enraged else 1):
				for i in 6:
					_waves.append([0.15 if i == 0 else 0.13, "link", side * 10 + i])
			_waves.append([0.7, "wait", 0])
		"pull":
			_waves.append([0.1, "pull", 0])
			_waves.append([PULL_TIME, "mark", 0])
			_waves.append([LEAP_TIME, "land", 0])
	# The pause lets the last volley be seen before the shield drops.
	_waves.append([0.25, "rest", 0])
	_wave_wait = _waves[0][0]


func _step_waves(delta: float, hero: Node2D) -> void:
	_wave_wait -= delta
	if _wave_wait > 0:
		return
	var wave: Array = _waves.pop_front()
	if not _waves.is_empty():
		_wave_wait = _waves[0][0]
	if not hero.is_alive():
		_waves.clear()
	var enraged := _enraged_attack
	var index: int = wave[2]
	var from := position + Vector2(0, -radius)
	var aim := from.direction_to(hero.position + Vector2(0, -6))
	var shot: String = _boss["projectile"]
	match wave[1]:
		"ring":
			# An enraged boss fills the ring with its stronger projectile.
			if enraged and _boss["ult_projectile"] != "":
				shot = _boss["ult_projectile"]
			var count := 16 if enraged else 12
			Sound.play("bossattack")
			# Every other ring is turned half a step, so the gap has to be found again.
			for i in count:
				shoot.emit(shot, from, Vector2.from_angle(TAU * (i + 0.5 * (index % 2)) / count + _attack * 0.2), 85.0, damage * 0.6, "")
		"aimed":
			var count := 5 if enraged else 3
			Sound.play("bossattack")
			for i in count:
				shoot.emit(shot, from, aim.rotated((i - (count - 1) / 2.0) * 0.24), 140.0, damage * 0.7, "")
		"aim":
			_aimed = position.direction_to(hero.position)
		"dash":
			Sound.play("bossattack")
			_charge = _aimed * CHARGE_SPEED
			_charge_left = CHARGE_TIME
			_aimed = Vector2.ZERO
		"rain":
			# The first falls on the hero, the rest around.
			var at: Vector2 = hero.position
			if index > 0:
				at += Vector2.from_angle(randf() * TAU) * randf_range(22.0, 64.0)
			tell.emit({"kind": "circle", "position": at, "radius": 26.0, "fill": 0.8, "damage": damage * 0.8})
		"wave":
			Sound.play("bossattack")
			tell.emit({"kind": "wave", "position": position, "radius": 240.0, "damage": damage * 0.7})
		"pull":
			Sound.play("teleport")
			_pulling = PULL_TIME
			tell.emit({"kind": "suck", "position": position, "radius": 96.0, "fill": PULL_TIME})
		"mark":
			_leap_from = position
			_leap_to = room.free_near(hero.position) if room else hero.position
			_leap_time = LEAP_TIME
			_leaping = LEAP_TIME
			Sound.play("jump")
			tell.emit({"kind": "circle", "position": _leap_to, "radius": 46.0, "fill": LEAP_TIME, "damage": damage})
		"land":
			position = _leap_to
			_leaping = 0.0
			_sprite.position.y = ground
			Sound.play("rockfall")
			if _boss["id"] == "slime":
				tell.emit({"kind": "puddle", "position": position, "radius": 24.0, "fill": 7.0})
		"hop":
			_leap_from = position
			var toward: Vector2 = _leap_from + (hero.position - _leap_from).limit_length(120.0)
			_leap_to = room.free_near(toward) if room else toward
			_leap_time = HOP_TIME
			_leaping = HOP_TIME
			Sound.play("jump")
			tell.emit({"kind": "circle", "position": _leap_to, "radius": 34.0, "fill": HOP_TIME, "damage": damage * 0.8})
		"paw":
			Sound.play("bossattack")
			tell.emit({"kind": "cone", "position": position, "radius": 110.0 if enraged else 90.0, "half": 0.6,
				"direction": position.direction_to(hero.position), "fill": 0.55, "damage": damage})
		"root":
			Sound.play("bossattack")
			# Every other volley fills the gaps of the one before.
			var lines := 5 if enraged else 3
			var way := position.direction_to(hero.position).rotated(0.22 * (index % 2))
			for i in lines:
				tell.emit({"kind": "line", "position": position, "direction": way.rotated((i - (lines - 1) / 2.0) * 0.44),
					"length": 340.0, "width": 18.0, "fill": 0.8, "damage": damage * 0.8})
		"sight":
			_aimed_lunge = position.direction_to(hero.position)
			tell.emit({"kind": "line", "position": position, "direction": _aimed_lunge, "length": LUNGE_SPEED * CHARGE_TIME,
				"width": 28.0, "fill": 0.55, "damage": damage})
		"thrust":
			Sound.play("sword")
			_charge = _aimed_lunge * LUNGE_SPEED
			_charge_left = CHARGE_TIME
		"spin":
			tell.emit({"kind": "circle", "position": position, "radius": 56.0, "fill": 0.45, "damage": damage})
		"link":
			# A row of spikes that walks from the lich through where the hero stood.
			if index % 10 == 0:
				_chain_from = position
				var side := 0.0 if index < 10 else 0.5
				_chain_step = position.direction_to(hero.position).rotated(side) * maxf(position.distance_to(hero.position) / 4.0, 30.0)
			tell.emit({"kind": "circle", "position": _chain_from + _chain_step * (index % 10 + 1), "radius": 20.0, "fill": 0.6, "damage": damage * 0.8})
		"summon":
			Sound.play("summon")
			for side in [-40.0, 40.0]:
				summon.emit(_boss["helper"], position + Vector2(side, 0))
		_:
			Signatures.play(self, hero, wave[1], index)
	if _waves.is_empty():
		_timer = (RAGE_REST + RAGE_WARNING) if enraged else (REST + WARNING)
