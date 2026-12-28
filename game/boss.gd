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
const FEET := {"boss": 35.0, "mini": 12.0}
## The blow of a mini-boss lands this long after it starts to move, and its last raised frame.
const MINI_SWING := 0.6
const MINI_RAISED := 5
const GIRTH := 1.25
## Where the sprite stands on the floor.
var ground := 0.0
const WARNING := 0.6
const RAGE_WARNING := 0.45
## Seconds between attacks, when the boss can be hurt and nothing new flies.
const REST := 0.45
const RAGE_REST := 0.25
## Damage a second that counts in full is this share of the health: no gun melts a boss.
const CAP_SHARE := {"boss": 1.0 / 45.0, "mini": 1.0 / 25.0}
## What is left of the damage above the cap.
const OVER_CAP := 0.2
## A big boss changes under this share of health, and again when it is enraged.
const SECOND_PHASE := 0.66
## The time a boss takes to change, shielded: as long as the change is drawn.
const PHASE_PAUSE := 1.8
## The three forms of a floor boss in the pack: what each animation is called in each.
const FORMS: Array = [
	{"idle": "idle", "move": "walk", "atk": "atk", "shoot": "shoot", "ult": "shoot", "proj": "proj"},
	{"idle": "ridle", "move": "rwalk", "atk": "ratk", "shoot": "rult", "ult": "rult", "proj": "uproj", "change": "enrage"},
	{"idle": "p3idle", "move": "p3walk", "atk": "p3atk", "shoot": "p3shoot", "ult": "p3ult", "proj": "p3proj", "change": "cut23"},
]
## Bosses whose sheets are named after what they do.
const OTHER_NAMES := {
	"knight": [{"atk": "slash", "shoot": "charge", "ult": "charge"}, {"atk": "rslash", "shoot": "rslash", "ult": "rwhirl"}, {}],
	"lich": [{"atk": "slam", "shoot": "cast", "ult": "cast"}, {"atk": "rslam", "shoot": "rcast", "ult": "rnova"}, {}],
	"slime": [{"atk": "jump", "shoot": "spit", "ult": "split"}, {"atk": "rjump", "shoot": "rspit", "ult": "rburst"}, {}],
}
## How a move is drawn: a blow at the ground, something thrown, or a great cast. "move:pose" in the table says otherwise.
const POSES := {"atk": ["paws", "smash", "lunge", "charge", "ram", "stomp", "scythe", "hops", "tentacles", "halves", "crawl", "pounce"],
	"shoot": ["aimed", "tomes", "spit", "breath", "laser", "eyes", "souls", "shards", "snipe"]}
## Moves that go on for a while: the body holds the middle of its cast until they are over.
const HELD: Array[String] = ["laser", "breath", "tomes"]
## Brushing against it costs less than being struck.
const TOUCH := 0.6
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

## How far from the hero each move can strike: nearest and farthest. Out of these it is not used at all.
const REACHES := {"paws": [0, 95], "halves": [0, 120], "smash": [0, 145], "scythe": [0, 155], "stomp": [0, 230], "wave": [0, 220],
	"ring": [0, 230], "hops": [40, 420], "breath": [0, 180], "spit": [0, 145], "roots": [40, 330], "lunge": [40, 200], "pull": [60, 420],
	"chain": [50, 420], "charge": [80, 240], "ram": [90, 420], "aimed": [60, 420], "laser": [60, 420], "tomes": [60, 420],
	"souls": [60, 420], "snipe": [90, 420], "crawl": [70, 420], "pounce": [90, 420]}
## The steps that strike only round the body: when the hero has walked out of them the rest of the move is dropped.
const CLOSE_STEPS := {"paw": 105.0, "half": 140.0, "smash": 160.0, "scythe": 170.0, "spit": 155.0}
## Moves that catch one who stands, and moves that cut the way of one who runs.
const PIN: Array[String] = ["smash", "rain", "goldrain", "eyes", "aimed", "breath", "shards", "snipe", "cross"]
const HEAD_OFF: Array[String] = ["roots", "tentacles", "laser", "chain", "lunge", "ram", "ring", "tomes", "pull", "snare", "crawl", "pounce"]
## Shapes whose warning grows shorter as the boss grows quicker; the others last as long as they last.
const WARNED: Array[String] = ["circle", "cone", "line", "ring", "beam", "breath", "suck"]
## What every floor below the first adds to a boss: its quickness, and the weight of its blows.
const QUICKER := 0.13
const QUICKEST := 1.65
## The first floor is where bosses are learnt; the last is where they are met.
const WEIGHT: Array[float] = [0.64, 0.68, 0.85, 1.05, 1.18]
const HEAVIER := 0.1

## How deep the fight is, from 0 on the first floor.
var depth := 0
## The speed of its attacks: warnings, volleys, leaps and rests all run by it.
var tempo := 1.0
## Off, the moves simply follow one another as they are listed.
var planned := true
## The move decided on when the warning began, and how many moves ago each one was used.
var _next := ""
var _used := {}
## Where the hero has been heading lately, dashes left out.
var _heading := Vector2.ZERO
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
var _pose := "atk"
var _move := ""
## Seconds left of the change from one form into the next.
var _changing := 0.0
var _roared := false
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
## Full-strength damage still allowed; refills by _cap a second.
var _budget := 0.0
## The bubble over the boss while it cannot be hurt.
## What the body covers, from the middle of its sprite.
var _box := Rect2()
var _shield := Node2D.new()


## Makes it a boss of a deeper floor: quicker, heavier, and with more blows to every attack.
func deepen(floors: int) -> void:
	depth = maxi(floors, 0)
	tempo = minf(1.0 + QUICKER * depth, QUICKEST)
	damage *= WEIGHT[mini(depth, 4)] + HEAVIER * clampi(depth - 4, 0, 3)


## So many blows on the first floor, one more on the third and the fifth.
func times(blows: int) -> int:
	return blows + mini(depth / 2, 3)


## A warning as this boss gives it.
func hastened(shape: Dictionary) -> Dictionary:
	if tempo != 1.0 and shape["kind"] in WARNED and shape["fill"] != INF:
		shape["fill"] /= tempo
	return shape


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
	build(sheets(id, 1), -radius)
	_once()
	# Each boss is drawn as large as it is, with its feet where the floor is.
	var box := SpriteLibrary.body(_boss["idle"])
	ground = -radius / GIRTH + FEET[_boss["kind"]] - box.end.y
	_sprite.position.y = ground
	chest = radius
	girth = radius
	top = radius * 2.0
	if _boss["kind"] == "mini":
		top = -(ground + box.position.y)
		chest = top - box.size.y / 2.0
		girth = clampf(box.size.x * 0.3, radius, 20.0)
	_status_icon.position.y = ground + box.position.y - 6.0
	# The bubble is round the body it guards, wherever the sprite has it.
	_box = box
	_shield.position = Vector2(0, ground + box.get_center().y)
	_shield.visible = false
	_shield.draw.connect(_draw_shield)
	add_child(_shield)


## The sheets of one form of a boss: animation -> sprite id. A mini-boss has one form.
static func sheets(kind: String, form: int) -> Dictionary:
	var row: Dictionary = Data.bosses[kind]
	var map := {}
	if row["kind"] == "mini":
		map = {"idle": row["idle"], "move": row["move"], "atk": row["attack"], "shoot": row["shoot"], "ult": row["shoot"]}
		if row["hit"] != "":
			map["hit"] = row["hit"]
		return map
	var names: Dictionary = FORMS[form - 1].duplicate()
	if OTHER_NAMES.has(kind):
		names.merge(OTHER_NAMES[kind][form - 1], true)
	for animation: String in ["idle", "move", "atk", "shoot", "ult", "change"]:
		var sprite := "boss-%s-%s" % [kind, names.get(animation, "")]
		if names.has(animation) and SpriteLibrary.has(sprite):
			map[animation] = sprite
	if form == 1 and SpriteLibrary.has("boss-%s-hit" % kind):
		map["hit"] = "boss-%s-hit" % kind
	return map


## Blows and casts play through once; standing and walking go round.
func _once() -> void:
	for animation: StringName in [&"atk", &"shoot", &"ult", &"change"]:
		if _sprite.sprite_frames.has_animation(animation):
			_sprite.sprite_frames.set_animation_loop(animation, false)


## The sprite of what the boss throws in the form it is in.
func projectile() -> String:
	var sprite := "boss-%s-%s" % [id, FORMS[phase - 1]["proj"]]
	return sprite if _boss["kind"] == "boss" and SpriteLibrary.has(sprite) else _boss["projectile"]


func _pose_now() -> void:
	if not _sprite.sprite_frames.has_animation(_pose):
		return
	_sprite.play(_pose)
	_sprite.set_frame_and_progress(0, 0.0)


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
		_step_waves(delta * tempo, hero)
	else:
		_timer -= delta * tempo
	var warning := not attacking and _timer < (RAGE_WARNING if enraged else WARNING)
	_heading = _heading.lerp(hero.velocity.limit_length(hero.speed), 1.0 - exp(-delta * 6.0))
	if warning and _next == "":
		_next = _choose(hero)
		Sound.play("bosswarn")
	if _flash <= 0 and warning and fmod(_timer, 0.2) > 0.1:
		_sprite.modulate = Color(1.8, 1.2, 0.6)
	elif guarded() and _flash <= 0:
		_sprite.modulate = Color(0.65, 0.8, 1.6)
	if _charge_left > 0:
		_charge_left -= delta * tempo
		velocity = _charge * tempo
	elif warning or attacking or not hero.is_alive():
		velocity = Vector2.ZERO
	else:
		var toward: Vector2 = position.direction_to(hero.position) if not room or room.walks(position, hero.position) else room.way(position, hero.position)
		velocity = toward * speed * (1.5 if enraged else 1.0)
	velocity *= pace
	_drag_and_leap(delta * tempo, hero)
	_room_blows(delta * tempo, hero)
	_sprite.flip_h = hero.position.x < position.x
	# Whoever stands behind it must not be lost.
	var hidden := _box.grow_individual(-_box.size.x * 0.12, -8.0, -_box.size.x * 0.12, 0.0).has_point(hero.position - position - Vector2(0, ground + 10.0))
	var behind: bool = hero.position.y <= position.y + 1.0 and hidden
	_sprite.self_modulate.a = move_toward(_sprite.self_modulate.a, 0.45 if behind else 1.0, delta * 4.0)
	move_and_slide()
	if enraged and not _roared:
		_roared = true
		roared.emit(self)
		Sound.play("roar")
	_hit_left -= delta
	if hp < _health and _sprite.sprite_frames.has_animation("hit"):
		_hit_left = 0.12
	_health = hp
	_changing -= delta
	if _changing <= 0:
		_animate(warning, attacking)
	queue_redraw()
	_shield.visible = guarded()
	_shield.queue_redraw()
	_shake_off(delta, hero)
	if pace > 0 and _leaping <= 0 and position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage * TOUCH, called())
	if not attacking and _timer <= 0 and hero.is_alive():
		if not _change_phase(enraged):
			_act(hero, enraged)


## A cast is started by the step that strikes; between them the body stands or walks.
func _animate(warning: bool, attacking: bool) -> void:
	# A mini-boss lifts its arm through the warning, so that it comes down with the strike.
	if warning and _boss["kind"] == "mini":
		var next := _pose_of(_next if _next != "" else _moves[_attack % _moves.size()])
		if _sprite.animation != next or not _sprite.is_playing():
			_pose = next
			_pose_now()
		_sprite.speed_scale = MINI_SWING / ((RAGE_WARNING if hp < max_hp * rage_at else WARNING) + 0.1) * tempo
		return
	if attacking or _charge_left > 0:
		if _sprite.animation != _pose:
			_pose_now()
		elif _move in HELD:
			var middle := int(_sprite.sprite_frames.get_frame_count(_pose) * 0.6)
			if _sprite.frame >= middle:
				_sprite.pause()
				_sprite.frame = middle
		return
	var wanted := "hit" if _hit_left > 0 and not warning else "idle" if warning or velocity == Vector2.ZERO else "move"
	if not _sprite.sprite_frames.has_animation(wanted):
		wanted = "idle"
	# The end of a blow is let play before the body goes back to walking.
	if _sprite.animation in [&"atk", &"shoot", &"ult"] and _sprite.is_playing() and not warning:
		return
	if _sprite.animation != wanted or not _sprite.is_playing():
		_sprite.play(wanted)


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
	_next = ""
	_shielding = true
	_waves = [[PHASE_PAUSE, "rest", 0]]
	_wave_wait = PHASE_PAUSE * tempo
	_enraged_attack = enraged
	# The next form stands up where the last one was.
	_sprite.sprite_frames = SpriteLibrary.animations(sheets(id, phase))
	_box = SpriteLibrary.body(sheets(id, phase)["idle"])
	_once()
	if _sprite.sprite_frames.has_animation(&"change"):
		_sprite.play(&"change")
		_changing = PHASE_PAUSE
	else:
		_sprite.play(&"idle")
	if phase < 3:
		SpriteLibrary.warm(sheets(id, phase + 1).values())
	else:
		SpriteLibrary.warm([_boss["death"]])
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
		tell.emit({"kind": "circle", "position": hero.position, "radius": 22.0, "fill": 1.0, "damage": damage * 0.6})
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
	var box := SpriteLibrary.body(_boss["idle"])
	var size: float = maxf(box.size.x, box.size.y) * 0.6
	var picture := SpriteLibrary.frame("fx-boss-shield", int(Time.get_ticks_msec() / 100) % 6)
	_shield.draw_texture_rect(picture, Rect2(-Vector2(size, size), Vector2(size, size) * 2), false, Color(1, 1, 1, 0.55))


func called() -> String:
	return title


func _pose_of(entry: String) -> String:
	var move := entry.get_slice(":", 0)
	return entry.get_slice(":", 1) if ":" in entry else "atk" if move in POSES["atk"] else "shoot" if move in POSES["shoot"] else "ult"


## Where the hero will be in a moment if nothing changes, inside the walls.
func ahead(hero: Node2D, time: float) -> Vector2:
	var spot: Vector2 = hero.position + _heading * time
	return spot.clamp(room.inner().position + Vector2(8, 8), room.inner().end - Vector2(8, 8)) if room else spot


## Where a blow with a warning of this length will find the hero. One that comes in a volley takes
## turns: the even ones fall where the hero stands, the odd ones where it is running to.
const SIGHT := 0.85
func meet(hero: Node2D, warned: float, turn := 1) -> Vector2:
	return hero.position if turn % 2 == 0 else ahead(hero, warned * SIGHT / tempo)


func toward(hero: Node2D, warned: float, turn := 1) -> Vector2:
	var way := position.direction_to(meet(hero, warned, turn))
	return way if way != Vector2.ZERO else position.direction_to(hero.position)


## The way to where the hero will be.
func lead(hero: Node2D, time: float) -> Vector2:
	var way := position.direction_to(ahead(hero, time))
	return way if way != Vector2.ZERO else position.direction_to(hero.position)


## The move that suits where the hero is and what it is doing; the same one never comes twice running.
func _choose(hero: Node2D) -> String:
	if not planned or _moves.size() == 1:
		return _moves[_attack % _moves.size()]
	var away := position.distance_to(hero.position)
	var running: bool = _heading.length() > hero.speed * 0.5
	var best := ""
	var most := -INF
	for entry: String in _moves:
		var move := entry.get_slice(":", 0)
		var reach: Array = REACHES.get(move, [0, 420])
		var off := maxf(maxf(reach[0] - away, away - reach[1]), 0.0)
		# A blow that cannot land is not struck, unless there is nothing else at all.
		var worth := 1.0 if off <= 0.0 else -10.0 - off / 90.0
		if move in (HEAD_OFF if running else PIN):
			worth += 0.4
		# What has not been seen for long grows on it; what was just done does not come again.
		var ago: int = _used.get(entry, 4)
		worth += -3.0 if ago == 0 else 0.22 * mini(ago, 4)
		worth += randf() * 0.3
		if worth > most:
			most = worth
			best = entry
	return best


## Queues the steps of the next move.
func _act(hero: Node2D, enraged: bool) -> void:
	var entry := _next if _next in _moves else _choose(hero)
	_next = ""
	for other: String in _used:
		_used[other] += 1
	_used[entry] = 0
	var move := entry.get_slice(":", 0)
	_move = move
	_attack += 1
	_enraged_attack = enraged
	_shielding = move in SHIELDED
	_pose = _pose_of(entry)
	# The lich raises a spike under whoever it strikes at.
	if _boss["id"] == "lich" and _pose == "atk":
		slam.emit("boss-lich-spike", position if enraged else hero.position, radius + 30.0 if enraged else 12.0)
	if _boss["kind"] != "mini":
		_pose_now()
	Signatures.queue(self, move, enraged)
	match move:
		"ring":
			for i in times(4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.34, "ring", i])
		"aimed":
			for i in times(5 if enraged else 4):
				_waves.append([0.15 if i == 0 else 0.24, "aimed", i])
		"charge":
			for i in (3 if enraged else 2):
				_waves.append([0.05 if i == 0 else CHARGE_TIME + 0.1, "aim", i])
				_waves.append([DASH_PAUSE, "dash", i])
			# Only a mini-boss ends its rushes with a ring of shots.
			if _boss["kind"] == "mini":
				_waves.append([CHARGE_TIME + 0.1, "ring", 0])
		"summon":
			_waves.append([0.4, "summon", 0])
			if _boss["kind"] == "mini":
				for i in (3 if enraged else 2):
					_waves.append([0.35, "aimed", i])
			else:
				_waves.append([0.5, "wait", 0])
		"smash":
			for i in times(4 if enraged else 3):
				_waves.append([0.1 if i == 0 else 0.75, "smash", i])
			_waves.append([0.7, "wait", 0])
		"rain":
			for i in times(9 if enraged else 7) + depth / 2:
				_waves.append([0.15 if i == 0 else 0.3, "rain", i])
			_waves.append([0.8, "wait", 0])
		"wave":
			for i in (3 if enraged else 2):
				_waves.append([0.2 if i == 0 else 0.6, "wave", i])
			_waves.append([0.9, "wait", 0])
		"paws":
			for i in times(4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.5, "paw", i])
			_waves.append([0.6, "wait", 0])
		"roots":
			for i in times(3 if enraged else 2):
				_waves.append([0.15 if i == 0 else 0.7, "root", i])
			_waves.append([0.8, "wait", 0])
		"hops":
			for i in times(4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.2, "hop", i])
				_waves.append([HOP_TIME, "land", i])
		"lunge":
			for i in times(3 if enraged else 2):
				_waves.append([0.15 if i == 0 else 0.3, "sight", i])
				_waves.append([0.55, "thrust", i])
				_waves.append([CHARGE_TIME, "spin", i])
				_waves.append([0.5, "wait", i])
		"chain":
			for side in (2 if enraged else 1):
				for i in 6:
					_waves.append([0.15 if i == 0 else 0.13, "link", side * 10 + i])
			_waves.append([0.7, "wait", 0])
		"halves":
			for i in times(4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.7, "half", i])
			_waves.append([0.8, "wait", 0])
		"cross":
			for i in times(4 if enraged else 3):
				_waves.append([0.15 if i == 0 else 0.6, "cross", i])
			_waves.append([0.8, "wait", 0])
		"snare":
			for i in times(2):
				_waves.append([0.15 if i == 0 else 0.7, "snare", i])
				_waves.append([0.6, "rain", i])
			_waves.append([0.8, "wait", 0])
		"snipe":
			for i in times(5 if enraged else 4):
				_waves.append([0.15 if i == 0 else 0.38, "snipe", i])
			_waves.append([0.5, "wait", 0])
		"crawl":
			for i in times(10 if enraged else 8) + depth:
				_waves.append([0.15 if i == 0 else 0.17, "crawl", i])
			_waves.append([0.6, "wait", 0])
		"pounce":
			for i in times(3 if enraged else 2):
				_waves.append([0.15 if i == 0 else 0.25, "mark", i])
				_waves.append([LEAP_TIME, "land", i])
		"pull":
			_waves.append([0.1, "pull", 0])
			_waves.append([PULL_TIME, "mark", 0])
			_waves.append([LEAP_TIME, "land", 0])
	# The pause lets the last volley be seen before the shield drops.
	_waves.append([0.25, "rest", 0])
	# A shot leaves when the arm has come forward, not when it starts to move.
	if _boss["kind"] != "mini" and _waves[0][1] in ["ring", "aimed", "tome", "wall"]:
		_waves[0][0] = maxf(_waves[0][0], 0.45)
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
	# The hero has walked out from under the blows: enough of this, something that reaches.
	if planned and position.distance_to(hero.position) > CLOSE_STEPS.get(wave[1], INF):
		_waves.clear()
		_timer = WARNING * 0.7
		return
	var enraged := _enraged_attack
	var index: int = wave[2]
	var from := position + Vector2(0, -chest)
	# A volley flies to where the hero is going, every other one to where it is.
	var flight := from.distance_to(hero.position) / (140.0 * tempo) if index % 3 != 2 else 0.0
	var aim := from.direction_to(ahead(hero, flight) + Vector2(0, -6))
	var shot := projectile()
	# Each new strike is drawn again; a volley that follows at once rides on the same swing.
	if not wave[1] in ["wait", "rest", "aim", "dash", "land", "mark"] and not _move in HELD \
			and (not _sprite.is_playing() or _sprite.animation != _pose):
		_pose_now()
		if _boss["kind"] == "mini" and _sprite.sprite_frames.has_animation(_pose):
			_sprite.frame = MINI_RAISED
	match wave[1]:
		"ring":
			var count := 16 if enraged else 12
			Sound.play("bossattack")
			# Every other ring is turned half a step, so the gap has to be found again.
			for i in count:
				shoot.emit(shot, position + Vector2(0, -radius), Vector2.from_angle(TAU * (i + 0.5 * (index % 2)) / count + _attack * 0.2), 85.0 * tempo, damage * 0.6, "")
		"aimed":
			var count := 5 if enraged else 3
			Sound.play("bossattack")
			for i in count:
				shoot.emit(shot, from, aim.rotated((i - (count - 1) / 2.0) * 0.24), 140.0 * tempo, damage * 0.7, "")
		"aim":
			_aimed = lead(hero, (DASH_PAUSE + position.distance_to(hero.position) / CHARGE_SPEED * 0.6) / tempo)
		"dash":
			Sound.play("bossattack")
			_charge = _aimed * CHARGE_SPEED
			_charge_left = CHARGE_TIME
			_aimed = Vector2.ZERO
		"rain":
			# Under the feet, then where they are running to, and under them again.
			tell.emit({"kind": "circle", "position": meet(hero, 0.8, index), "radius": 28.0, "fill": 0.8, "damage": damage * 0.8})
		"smash":
			Sound.play("rockfall")
			# The ground in front of the boss, towards the hero; in the last form it quakes outwards too.
			var goal := meet(hero, 0.75, index)
			var reach := clampf(position.distance_to(goal), radius, radius + 90.0)
			var where := position + position.direction_to(goal) * reach
			tell.emit({"kind": "circle", "position": where, "radius": 46.0, "fill": 0.75, "damage": damage})
			if phase == 3 and index == 1:
				tell.emit({"kind": "wave", "position": position, "radius": 240.0, "damage": damage * 0.6})
		"wave":
			Sound.play("bossattack")
			tell.emit({"kind": "wave", "position": position, "radius": 240.0, "damage": damage * 0.7})
		"pull":
			Sound.play("teleport")
			_pulling = PULL_TIME
			tell.emit({"kind": "suck", "position": position, "radius": 96.0, "fill": PULL_TIME})
		"mark":
			_leap_from = position
			var goal := meet(hero, LEAP_TIME, index + 1)
			_leap_to = room.free_near(goal) if room else goal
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
			var goal: Vector2 = _leap_from + (meet(hero, HOP_TIME, index + 1) - _leap_from).limit_length(150.0)
			_leap_to = room.free_near(goal) if room else goal
			_leap_time = HOP_TIME
			_leaping = HOP_TIME
			Sound.play("jump")
			tell.emit({"kind": "circle", "position": _leap_to, "radius": 34.0, "fill": HOP_TIME, "damage": damage * 0.8})
		"paw":
			Sound.play("bossattack")
			tell.emit({"kind": "cone", "position": position, "radius": 110.0 if enraged else 90.0, "half": 0.6,
				"direction": toward(hero, 0.55, index), "fill": 0.55, "damage": damage})
		"root":
			Sound.play("bossattack")
			# The middle one goes for the hero each time.
			var lines := 5 if enraged else 3
			var way := toward(hero, 0.8, index + 1)
			for i in lines:
				tell.emit({"kind": "line", "position": position, "direction": way.rotated((i - (lines - 1) / 2.0) * 0.44),
					"length": 340.0, "width": 18.0, "fill": 0.8, "damage": damage * 0.8})
		"sight":
			_aimed_lunge = toward(hero, 0.7)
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
				_chain_step = toward(hero, 0.9).rotated(side) * maxf(position.distance_to(hero.position) / 4.0, 30.0)
			tell.emit({"kind": "circle", "position": _chain_from + _chain_step * (index % 10 + 1), "radius": 20.0, "fill": 0.6, "damage": damage * 0.8})
		"half":
			Sound.play("bossattack")
			# The whole side of it that the hero is on.
			tell.emit({"kind": "cone", "position": position, "radius": 135.0, "half": PI / 2, "direction": position.direction_to(hero.position),
				"fill": 0.8, "damage": damage})
		"cross":
			Sound.play("bossattack")
			# Two lines from wall to wall that meet under the hero, upright and then aslant.
			var middle := meet(hero, 0.75, index)
			for i in 2:
				var way := Vector2.from_angle(PI / 2 * i + (PI / 4 if index % 2 else 0.0))
				var root: Vector2 = middle - way * Signatures._to_wall(middle, -way)
				tell.emit({"kind": "line", "position": root, "direction": way, "length": Signatures._to_wall(root, way), "width": 20.0,
					"fill": 0.75, "damage": damage * 0.8})
		"snare":
			Sound.play("summon")
			# Stay in the middle; and then do not.
			tell.emit({"kind": "ring", "position": meet(hero, 0.8), "radius": 100.0, "inner": 26.0, "fill": 0.8, "damage": damage * 0.8})
		"snipe":
			Sound.play("bossattack")
			var way := toward(hero, 0.6, index)
			tell.emit({"kind": "line", "position": position, "direction": way, "length": Signatures._to_wall(position, way), "width": 16.0,
				"fill": 0.6, "damage": damage * 0.8})
		"crawl":
			# The ground breaks open towards the hero and turns whenever the hero does.
			if index == 0:
				Sound.play("rockfall")
				_chain_from = position
			_chain_from = _chain_from.move_toward(meet(hero, 0.6), 38.0)
			tell.emit({"kind": "circle", "position": _chain_from, "radius": 22.0, "fill": 0.6, "damage": damage * 0.8})
		"summon":
			Sound.play("summon")
			for side in [-40.0, 40.0]:
				summon.emit(_boss["helper"], position + Vector2(side, 0))
		_:
			Signatures.play(self, hero, wave[1], index)
	if _waves.is_empty():
		_timer = (RAGE_REST + RAGE_WARNING) if enraged else (REST + WARNING)
