extends "res://game/boss.gd"
## The guard of the Heart, the last boss: four forms, and a list of blows for each. What breaks the
## game itself (rewinding, the broken screen, the false victory) is staged by game/finale.gd.
##
## He is as tall as the hall, and is not always in it. The fight goes in turns: "away" (his hands and
## eyes fight for him, game/limb.gd), "coming", "great" (the blows that need the whole of him), "open"
## (out of breath, and hurt far more), "leaving", and away again.

## A drawn blow to lay on the floor: the properties of game/omen.gd.
signal omen(shape: Dictionary)
## Something only the finale can do: "rewind", "recall", "curtain:stop", "curtain:run", "wave",
## and the long blows of game/rule.gd: "downhill", "twelve", "toll". Of the turns: "limbs", "coming",
## "here", "heavy" (a blow of his whole weight has landed), "tired", "leaving".
signal trick(what: String)

const ROW := {"id": "final", "biome": "heart", "kind": "boss", "title": "Guard of the Heart", "idle": "boss-final-idle", "death": "boss-final-death",
	"projectile": "boss-final-proj", "helper": "", "radius": 30, "speed": 34, "damage": 19, "cost": 40, "toughness": 1.0, "moves": "claw"}
## What each form is called in the pack: animation -> sprite. The rest is shared by name.
const LOOKS: Array = [
	{"idle": "idle", "atk": "atk", "shoot": "shoot", "ult": "shoot", "blink": "blink", "rewind": "rewind", "recall": "recall", "sweep": "scythe", "count": "count"},
	{"idle": "ridle", "atk": "ratk", "shoot": "rult", "ult": "rult", "blink": "rblink", "rewind": "rrewind", "recall": "rrecall", "sweep": "rscythe", "count": "rhalofix"},
	{"idle": "p3idle", "atk": "p3atk", "shoot": "p3shoot", "ult": "p3ult", "blink": "p3blink", "rewind": "p3rewind", "recall": "p3recall", "sweep": "p3cage", "cut": "p3cutui"},
	{"idle": "p4idle", "atk": "p4atk", "shoot": "p4shoot", "ult": "p4ult", "blink": "p4blink", "rewind": "p4rewind", "recall": "p4recall", "sweep": "p4rain", "cut": "p4cutui"},
]
const PROJECTILES: Array[String] = ["boss-final-proj", "boss-final-uproj", "boss-final-p3proj", "boss-final-p3proj"]
## How much larger than the drawings he is.
const SIZE := 1.85
## The blows that need the whole of him, form by form, and those he strikes from wherever he is.
## Those of one bag are gone through in a shuffled order, so that each is seen.
const GREAT: Array = [
	["claw", "scythe", "halo", "volley", "twelve"],
	["downhill", "blinks", "halos", "claw", "scythe"],
	["cage", "spiral", "crush", "mirror", "burst", "claw"],
	["crushes", "blinks", "mirror", "burst", "claw"],
]
const FAR: Array = [
	["pillars", "feathers", "cuts"],
	["cuts", "hands", "ghosts", "rewind", "wave", "recall", "toll"],
	["stop", "run", "arms", "toll", "feathers"],
	["rain", "wave", "cutstorm", "rewind", "stoprun", "recall", "toll"],
]
## Everything he can do in each form.
const BLOWS: Array = [GREAT[0] + FAR[0], GREAT[1] + FAR[1], GREAT[2] + FAR[2], GREAT[3] + FAR[3]]
## The blow no fight should go without, its bag, and its place among the first ones of the form.
const EARLY: Array = [["twelve", "great", 2], ["downhill", "great", 0], ["toll", "far", 1], ["toll", "far", 1]]
## Great blows in a row, seconds without him, and seconds out of breath, form by form.
const ROW_OF: Array[int] = [2, 2, 2, 3]
const GONE: Array[float] = [11.0, 11.5, 12.0, 12.5]
const TIRED: Array[float] = [4.0, 3.8, 3.6, 3.4]
## What is done to a hand or an eye of his is felt by the whole of him, but not in full.
const SHARE := 0.85
## Pieces of stone cut out of the crater of fx-hands-floor.
const SLABS: Array[Rect2] = [Rect2(18, 79, 18, 29), Rect2(18, 88, 18, 20), Rect2(56, 84, 13, 23), Rect2(36, 100, 19, 9)]
## He does not climb out of the floor: he stands in it to the knees, or his crown would be off the screen.
const KNEES := 46.0
const COMING := 1.7
const LEAVING := 0.95
## Seconds of warning of his claws, and the second of the drawing at which they come down.
const CLAW_WARN := 1.2
const SWING := 0.7
## So far under the floor nothing of him is seen.
const DEEP := 285.0
## Seconds to breathe between two blows, form by form.
const RESTS: Array[float] = [0.75, 0.55, 0.45, 0.35]
## The same while his limbs strike too.
const FAR_RESTS: Array[float] = [2.6, 2.1, 1.8, 1.5]
## Its feet stand this far from the foot of every drawing.
const SOLES := 4.0
## Where it keeps to: the upper part of the hall, from which it is seen whole.
const HOME := Rect2(150, 134, 180, 14)
## The frame of a blow in which the arm is down in the floor: there it stays while he is out of breath.
const STUCK := 10

## Nothing hurts it, and it does nothing of its own: a scene is on.
var staged := true
## Health it does not fall under until the next scene has come.
var floor_hp := 1.0
## The room it fights in is small: it stays in the middle.
var pinned := Vector2.INF
var _clock := 0.0
## What is due: [time, what].
var _cues: Array = []
var _rest := 1.2
## What comes next, whatever the turn; the trainer and the finale put it here.
var _bag: Array = []
var _bags := {"great": [], "far": []}
var _seen_early := false
var _last := ""
var _home := Vector2(240, 128)
## An animation that plays once and is not cut short by standing.
var _acting := ""
## Blows struck in this form, for the finale to count by.
var struck := 0
## Someone else tells what happens now: it only stands there, and can be hurt.
var held := false
## Seconds in which it lets itself be hurt far more.
var _open_left := 0.0
## Seconds in which its body does no harm: it has been thrown, or it is on its way.
var _soft_left := 0.0
var _hurry := 1.0
## The pace of the drawing until the blow has landed.
var _slow := 1.0
var _own_pin := false
var turn := "great"
var _turn_left := 0.0
var _great_left := 3
## He is not in the hall: nothing of him can be hurt or bite, only his limbs.
var away := false
## He stays away until he is called: the place itself is his.
var bodiless := false
## The floor his far blows fall on.
var field := Rect2(16, 16, 448, 256)
## Seconds since he went.
var _gone := 0.0
## How far he is sunk into the floor, how far he wants to be, and how fast that changes.
var _depth := KNEES
var _deep := KNEES
var _haste := 300.0
## Cuts him off where the floor is.
var _veil := Control.new()
var _hole := Node2D.new()
var _rubble := Node2D.new()
var _shadow := Node2D.new()
var _throw := Vector2.ZERO


func setup_guard(health: float, damage_scale: float) -> void:
	id = "final"
	_boss = ROW
	is_boss = true
	max_hp = health
	hp = health
	full_hp = health
	cost = ROW["cost"]
	title = ROW["title"]
	damage = ROW["damage"] * damage_scale
	speed = ROW["speed"]
	radius = ROW["radius"]
	_moves = ["claw"]
	_cap = health / 75.0
	_budget = _cap
	build({"idle": "boss-final-idle"}, 0.0)
	_sprite.animation_changed.connect(_plant)
	dress(1)
	var box := SpriteLibrary.body("boss-final-idle")
	ground = -SpriteLibrary.frame("boss-final-idle").get_height() / 2.0 + SOLES
	_box = box
	chest = 40.0
	girth = 40.0
	top = 112.0
	_status_icon.position.y = -124.0 * SIZE
	_shield.visible = false
	add_child(_shield)
	_build_floor()
	# It has always been here: no circle, no wait.
	_spawn_left = 0.01


## Puts on a form: its sheets, and the blows that go with it.
func dress(form: int) -> void:
	phase = form
	var map := {}
	for animation: String in LOOKS[form - 1]:
		map[animation] = "boss-final-" + LOOKS[form - 1][animation]
	_sprite.sprite_frames = SpriteLibrary.animations(map, map.keys().filter(func(name: String) -> bool: return name != "idle"))
	_sprite.play(&"idle")
	_plant()
	_bag.clear()
	for bag: Array in _bags.values():
		bag.clear()
	_seen_early = false
	struck = 0
	_boss = ROW.merged({"projectile": PROJECTILES[form - 1]}, true)


## The sheets of a form, to be read ahead.
static func sheets_of(form: int) -> Array:
	return LOOKS[form - 1].values().map(func(name: String) -> String: return "boss-final-" + name)


## The hole he stands in when he is not whole above the floor, and the shadow he leaves behind.
func _build_floor() -> void:
	remove_child(_sprite)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.position = Vector2(-400, -500)
	_veil.size = Vector2(800, 500 + SOLES * SIZE)
	_veil.add_child(_sprite)
	_sprite.scale = Vector2.ONE * SIZE
	_hole.draw.connect(_draw_hole)
	_rubble.draw.connect(_draw_rubble)
	_shadow.top_level = true
	_shadow.z_index = -1
	_shadow.draw.connect(_draw_shadow)
	for node: Node in [_shadow, _hole, _veil, _rubble]:
		add_child(node)
	_seat()


## How deep he stands when nothing sinks him. The small drawings, of what is left of him in the end, stand on the floor.
func _knees() -> float:
	var frame := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
	return KNEES if frame == null or frame.get_height() > 100 else 0.0


## Puts the drawing as deep into the floor as he is.
func _seat() -> void:
	_sprite.position = Vector2(400, 500 + _depth)
	_veil.clip_contents = _depth > 1.0
	_veil.visible = not away


func _open_hole() -> float:
	return clampf(_depth / 40.0, 0.0, 1.0) if turn != "coming" else clampf((COMING - _turn_left) * 2.0, 0.0, 1.0)


func _draw_hole() -> void:
	var open := _open_hole()
	if open <= 0 or away:
		return
	for row: Array in [[1.0, Color("0b0816")], [0.86, Color("1a1030")], [0.7, Color("05030b")]]:
		_hole.draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.24) * open)
		_hole.draw_circle(Vector2.ZERO, 112.0 * row[0], row[1])
	_hole.draw_set_transform(Vector2.ZERO)


## Broken slabs along the near edge of the hole, over the cut.
func _draw_rubble() -> void:
	var open := _open_hole()
	if open <= 0 or away:
		return
	var picture := SpriteLibrary.frame("fx-hands-floor", 9)
	# From the ends to the middle, which lies nearest.
	for i in 13:
		var n := (6 - i / 2) * (1 if i % 2 == 0 else -1)
		var x := n * 17.5
		var at := Vector2(x, sqrt(maxf(1.0 - pow(x / 114.0, 2.0), 0.0)) * 25.0 + 3.0) * open
		# The slabs of the crater of a hand, without the hand.
		var piece := SLABS[0] if absi(n) == 6 else SLABS[1 + posmod(n * 5, 3)]
		var large := (1.5 + 0.25 * posmod(n * 7, 3)) * open
		_rubble.draw_set_transform(at, 0.0, Vector2(-large if n > 0 else large, large))
		_rubble.draw_texture_rect_region(picture, Rect2(Vector2(-piece.size.x / 2.0, 6.0 - piece.size.y), piece.size), piece)
	_rubble.draw_set_transform(Vector2.ZERO)


## While he is gone he looks over the far wall: a shape darker than the dark, and two eyes.
func _draw_shadow() -> void:
	var dim := clampf(_gone * 0.7, 0.0, 1.0)
	if dim <= 0 or bodiless:
		return
	var idle := "boss-final-" + String(LOOKS[phase - 1]["idle"])
	var picture := SpriteLibrary.frame(idle, int(_clock * 5.0) % int(SpriteLibrary.entry(idle)["frames"]))
	var large := SIZE * 1.12
	var rise := (1.0 - dim) * 60.0 + sin(_clock * 0.9) * 4.0
	var corner := Vector2(-picture.get_width() / 2.0, 0)
	# Only what is over the wall: head and shoulders.
	var seen := Rect2(0, 0, picture.get_width(), minf((118.0 - rise) / large, picture.get_height()))
	_shadow.draw_set_transform(Vector2(0, -100.0 + rise), 0.0, Vector2.ONE * large)
	_shadow.draw_texture_rect_region(picture, Rect2(corner, seen.size), seen, Color(0.1, 0.05, 0.2, 0.72 * dim))
	_shadow.draw_set_transform(Vector2.ZERO)
	if fmod(_clock, 4.3) < 0.16:
		return
	for side: float in [-1.0, 1.0]:
		var at := Vector2(side * 9.0 - 1.0, -100.0 + rise + 38.0 * large)
		_shadow.draw_rect(Rect2(at + Vector2(-4, -2), Vector2(8, 4)), Color(1.0, 0.25, 0.6, 0.35 * dim))
		_shadow.draw_rect(Rect2(at + Vector2(-2, -1), Vector2(4, 2)), Color(1.0, 0.8, 0.95, 0.95 * dim))


## Plays something that is not of its form, like a change between two of them.
func perform(sprite: String, loop := false) -> void:
	_show_up()
	var frames := _sprite.sprite_frames
	if frames.has_animation(&"scene"):
		frames.remove_animation(&"scene")
	SpriteLibrary._add(frames, &"scene", sprite)
	frames.set_animation_loop(&"scene", loop)
	_acting = "scene"
	_sprite.play(&"scene")
	_sprite.set_frame_and_progress(0, 0.0)
	_plant()


func projectile() -> String:
	return PROJECTILES[phase - 1]


## Every drawing stands on the same spot, however large its canvas is.
func _plant() -> void:
	var frame := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0) if _sprite.sprite_frames.has_animation(_sprite.animation) else null
	if frame:
		_sprite.offset.y = SOLES - frame.get_height() / 2.0


func guarded() -> bool:
	return staged or away


func is_awake() -> bool:
	return super() and not away


func hit(amount: float, push: Vector2) -> bool:
	if guarded() or hp <= floor_hp:
		return false
	super(minf(amount, hp - floor_hp), push)
	hp = maxf(hp, floor_hp)
	return false


## A blow at one of his limbs: as much of it as counts, by the same measure as a blow at him.
func feel(amount: float) -> float:
	if staged or hp <= floor_hp:
		return 0.0
	var full := minf(amount, _budget)
	_budget -= full
	var counted := full + (amount - full) * OVER_CAP
	lose(counted)
	return counted


func lose(amount: float) -> void:
	if staged:
		return
	hp = maxf(hp - amount * SHARE, minf(floor_hp, hp))


## Whether it has been brought down to where the next scene waits.
func spent() -> bool:
	return hp <= floor_hp + 0.5


func called() -> String:
	return title


## Forgets what it was about to do.
func halt() -> void:
	if _own_pin:
		_own_pin = false
		pinned = Vector2.INF
	_hurry = 1.0
	_soft_left = 0.0
	_throw = Vector2.ZERO
	_cues.clear()
	_rest = RESTS[phase - 1]
	_acting = ""
	velocity = Vector2.ZERO
	_charge_left = 0.0
	_open_left = 0.0
	_show_up()
	_begin_great()


func step(delta: float, hero: Node2D) -> void:
	if not _wake(delta):
		return
	_open_left -= delta
	var most := _cap * (3.0 if _open_left > 0 else 1.0)
	_budget = minf(_budget + most * delta, most)
	var before := hp
	var pace := maxf(_step_status(delta), 0.6)
	if _acting != "atk" or _sprite.frame >= 8:
		_slow = 1.0
	_sprite.speed_scale = _slow
	# As large as he is, a full white flash with every shot would hide him: he only lights up a little.
	if _flash > 0:
		_sprite.modulate = Color(1.35, 1.3, 1.35)
	hp = before if staged else maxf(hp, floor_hp)
	if away:
		hp = maxf(before, floor_hp)
	_heading = _heading.lerp(hero.velocity.limit_length(hero.speed), 1.0 - exp(-delta * 6.0))
	_depth = move_toward(_depth, _deep, _haste * delta)
	_gone = _gone + delta if away else 0.0
	_stand_by()
	_seat()
	if turn == "open":
		# The light in his chest beats: now.
		_sprite.modulate *= Color.WHITE.lerp(Color(1.5, 1.25, 1.5), 0.5 + 0.5 * sin(_clock * 9.0))
		_sprite.position.x += roundf(sin(_clock * 31.0))
	elif turn == "coming" and _depth > 0:
		_sprite.position.x += roundf(sin(_clock * 47.0) * 2.0)
	for node: Node2D in [_hole, _rubble, _shadow]:
		node.queue_redraw()
	_shadow.position = Vector2(lerpf(_shadow.position.x, clampf(hero.position.x, 110.0, 370.0), minf(delta * 0.8, 1.0)), 0)
	if _acting == "" and turn != "open":
		_sprite.flip_h = hero.position.x < position.x
	queue_redraw()
	if staged or held:
		return
	_soft_left -= delta
	_clock += delta * tempo
	for cue: Array in _cues.duplicate():
		if _clock >= cue[0]:
			_cues.erase(cue)
			cue[1].call(hero)
	if away:
		_step_away(delta, hero)
		return
	if turn in ["coming", "leaving"]:
		_turn_left -= delta
		if turn == "coming":
			_rise(hero)
		elif _turn_left <= 0:
			go()
		return
	_float(delta * pace, hero)
	if _soft_left <= 0 and hero.is_alive() and position.distance_to(hero.position) < radius + 4:
		hero.hurt(damage * TOUCH * 0.7, called())
	# It fades only when the hero is lost behind it.
	var hidden := Rect2(-52 * SIZE, -118 * SIZE + _depth, 104 * SIZE, 114 * SIZE - _depth).has_point(hero.position - position)
	_sprite.self_modulate.a = move_toward(_sprite.self_modulate.a, 0.45 if hidden else 1.0, delta * 4.0)
	if not _cues.is_empty() or not hero.is_alive():
		return
	if turn == "open":
		_turn_left -= delta
		if _turn_left <= 0:
			leave()
		return
	_rest -= delta * tempo
	if _rest > 0:
		return
	_rest = RESTS[phase - 1]
	if not _bag.is_empty():
		strike(pick(hero), hero)
	elif _great_left > 0:
		_great_left -= 1
		strike(pick(hero), hero)
	else:
		tire()


# --- turns ---

func _begin_great() -> void:
	turn = "great"
	_great_left = ROW_OF[phase - 1]


## In the hall at once, whatever he was about.
func _show_up() -> void:
	bodiless = false
	if not away and not turn in ["coming", "leaving"]:
		_deep = _knees()
		return
	if away:
		position = Vector2(position.x, HOME.position.y)
		_depth = DEEP
	away = false
	collision_layer = 4
	_deep = KNEES
	_haste = 900.0
	turn = "great"


## Out of breath: his arm is down in the floor and does not come free.
func tire() -> void:
	turn = "open"
	_turn_left = TIRED[phase - 1]
	open(_turn_left)
	_deep = 78.0
	_haste = 260.0
	act("atk")
	_sprite.set_frame_and_progress(STUCK - 3, 0.0)
	trick.emit("tired")


func leave() -> void:
	turn = "leaving"
	_open_left = 0.0
	_turn_left = LEAVING
	_soft_left = LEAVING
	_acting = ""
	if phase >= 3:
		# Through the air, and it closes behind him.
		_turn_left = 0.36
		_deep = _depth
		act("blink")
	else:
		_deep = DEEP
		_haste = DEEP / LEAVING
	trick.emit("leaving")


## He is gone, and his limbs come.
func go(for_good := false) -> void:
	bodiless = for_good
	away = true
	turn = "away"
	_turn_left = INF if for_good else GONE[phase - 1]
	_rest = 1.6
	_deep = DEEP
	_depth = DEEP
	_acting = ""
	velocity = Vector2.ZERO
	collision_layer = 0
	_seat()
	trick.emit("limbs")


## A limb is broken: he will come the sooner; at once when it was the last one.
func shorten(last: bool) -> void:
	if bodiless or not away:
		return
	_turn_left = minf(_turn_left - 1.6, 0.35 if last else INF)


func _step_away(delta: float, hero: Node2D) -> void:
	_turn_left -= delta
	if not _cues.is_empty() or not hero.is_alive():
		return
	if _turn_left <= 0:
		come(hero)
		return
	_rest -= delta * tempo
	# Nothing long is begun when he is about to come.
	if _rest <= 0 and _turn_left > 2.0:
		_rest = FAR_RESTS[phase - 1]
		strike(pick(hero), hero)


func come(hero: Node2D) -> void:
	away = false
	turn = "coming"
	_turn_left = COMING
	collision_layer = 4
	position = Vector2(clampf(hero.position.x, HOME.position.x, HOME.end.x), HOME.get_center().y)
	_depth = DEEP
	_deep = DEEP
	_acting = ""
	_sprite.self_modulate.a = 1.0
	# Whoever stands where he comes out has time to leave.
	_tell({"kind": "circle", "position": position, "radius": 74.0, "fill": 1.0, "damage": damage * 0.6})
	trick.emit("coming")


func _rise(hero: Node2D) -> void:
	if _turn_left < COMING - 0.85 and _deep > KNEES:
		_deep = KNEES
		if phase >= 3:
			# He tears his way out of the air instead.
			_depth = KNEES
			act("blink")
			_sprite.set_frame_and_progress(3, 0.0)
		else:
			_haste = DEEP / 0.5
	if _turn_left <= 0:
		_begin_great()
		_rest = 0.35
		_flip_to(hero)
		trick.emit("here")


func _flip_to(hero: Node2D) -> void:
	_sprite.flip_h = hero.position.x < position.x


func _stand_by() -> void:
	if turn == "open" and _sprite.animation == &"atk":
		if _sprite.frame >= STUCK:
			_sprite.pause()
			_sprite.frame = STUCK
		return
	if _acting != "" and not _sprite.is_playing():
		_acting = ""
	if _acting == "" and _sprite.animation != &"idle":
		_sprite.play(&"idle")
	if _acting == "scene" or staged:
		_deep = _knees()


## Drifts over its end of the hall, never quite still.
func _float(delta: float, hero: Node2D) -> void:
	if _throw != Vector2.ZERO:
		var wall := position + _throw * 900.0 * delta
		position.x = clampf(wall.x, 104.0, 376.0)
		if position.x != wall.x:
			_throw = Vector2.ZERO
			trick.emit("slam")
		return
	var goal := pinned
	if pinned == Vector2.INF:
		_home = Vector2(clampf(hero.position.x, HOME.position.x, HOME.end.x), HOME.position.y + (1.0 + sin(_clock * 0.7)) * HOME.size.y / 2.0)
		goal = _home
	if _acting == "" or _hurry > 1.0:
		position = position.move_toward(goal, speed * delta * (1.0 + 0.2 * phase) * _hurry)


## Lets itself be hurt for a while: the reward for having come through.
func open(seconds: float) -> void:
	_open_left = seconds


## Goes to a place of its own accord, fast, and keeps to it until the blow is over.
func settle(where: Vector2) -> void:
	pinned = where
	_own_pin = true
	_hurry = 6.0
	_soft_left = 1.2


## Its own blow takes it along: it hits the wall and stays there, dazed.
func thrown(way: Vector2, seconds: float) -> void:
	_throw = way
	_soft_left = seconds
	open(seconds)
	pinned = Vector2(104.0 if way.x < 0 else 376.0, position.y)
	_own_pin = true


## After a long blow: back to its own ways.
func let_go() -> void:
	if _own_pin:
		_own_pin = false
		pinned = Vector2.INF
	_hurry = 1.0
	if turn == "great":
		_deep = KNEES


## The next blow out of the bag of the turn; a bag is filled anew once it is empty.
func pick(hero: Node2D) -> String:
	if not _bag.is_empty():
		return _bag.pop_front()
	var name := "far" if away else "great"
	var bag: Array = _bags[name]
	if bag.is_empty():
		var fresh: Array = (FAR if away else GREAT)[phase - 1].duplicate()
		fresh.shuffle()
		if fresh[0] == _last:
			fresh.push_back(fresh.pop_front())
		var early: Array = EARLY[phase - 1]
		if early[1] == name and not _seen_early:
			_seen_early = true
			fresh.erase(early[0])
			fresh.insert(early[2], early[0])
		if bodiless:
			fresh = ["feathers", "ghosts", "feathers"]
		bag.assign(fresh)
	var next: String = bag.pop_front()
	# Claws are for whoever is near.
	if next == "claw" and position.distance_to(hero.position) > 190 and not bag.is_empty():
		bag.push_back(next)
		next = bag.pop_front()
	_last = next
	return next


func act(animation: String) -> void:
	if not _sprite.sprite_frames.has_animation(animation):
		return
	_acting = animation
	_sprite.play(animation)
	_sprite.set_frame_and_progress(0, 0.0)


## Something to do so many seconds from now, by the clock of its own haste.
func _at(time: float, what: Callable) -> void:
	_cues.append([_clock + time, what])


## The blow fills its time even when nothing of it is left to do.
func _until(time: float) -> void:
	_at(time, func(_hero: Node2D) -> void: let_go())


func _omen(kind: String, where: Vector2, share := 1.0, more := {}) -> void:
	var shape := {"kind": kind, "position": where, "damage": damage * share, "tempo": tempo}
	shape.merge(more, true)
	omen.emit(shape)


func _tell(shape: Dictionary) -> void:
	tell.emit(shape.merged({"style": "guard"}))


## Where the blows of the hall gather: its middle, or that of the small room.
func _middle() -> Vector2:
	return Vector2(240, 150) if pinned == Vector2.INF else pinned


## The whole of him comes down with it.
func _heavy(time: float) -> void:
	_at(time, func(_h: Node2D) -> void: trick.emit("heavy"))


func strike(blow: String, hero: Node2D) -> void:
	struck += 1
	match blow:
		"claw": _claw()
		"volley": _volley(3)
		"burst": _burst()
		"pillars": _pillars(2 if phase < 4 else 3)
		"halo": _halo(false)
		"halos": _halos()
		"feathers": _feathers(8)
		"rain": _rain()
		"scythe": _scythe()
		"cuts": _cuts([["cuts1"], ["cuts2"], ["cuts3"], ["cuts1"]][phase - 1])
		"cutstorm": _cuts(["cuts1", "cuts2", "cuts3"])
		"blinks": _blinks(2 if phase < 4 else 3)
		"hands": _hands()
		"arms": _arms()
		"ghosts": _ghosts()
		"cage": _cage()
		"spiral": _spiral()
		"crush": _crush(1)
		"crushes": _crush(3)
		"mirror": _mirror()
		"rewind", "recall", "wave":
			act("rewind" if blow == "rewind" else "recall" if blow == "recall" else "ult")
			_at(0.45, func(_h: Node2D) -> void: trick.emit(blow))
			_until(4.6 if blow == "rewind" else 3.4 if blow == "recall" else 4.2)
		"twelve", "downhill", "toll":
			act("count" if blow == "twelve" else "atk" if blow == "downhill" else "cut" if phase >= 3 else "ult")
			if blow == "twelve":
				# To the waist in the middle of the clock: the hours behind him must be seen.
				_deep = 104.0
				_haste = 220.0
			trick.emit(blow)
		"stop", "run":
			act("shoot")
			_at(0.3, func(_h: Node2D) -> void: trick.emit("curtain:" + blow))
			_until(2.9)
		"stoprun":
			act("shoot")
			var order := ["stop", "run", "stop"] if randf() < 0.5 else ["run", "stop", "run"]
			for i in 3:
				_at(0.3 + i * 1.5, func(_h: Node2D) -> void: trick.emit("curtain:" + order[i]))
			_until(5.6)


## The arm of someone as large as he: long in coming, and nothing stands where it lands.
func _swing_now(hero: Node2D, reach: float, half: float, warned: float) -> void:
	_flip_to(hero)
	act("atk")
	_slow = SWING / warned * tempo
	_tell({"kind": "cone", "position": position + Vector2(0, -14), "radius": reach, "half": half, "direction": toward(hero, 0.6), "fill": warned / tempo, "damage": damage})


## A swing over the side the hero is on, and one more when it is in a rage.
func _claw() -> void:
	for i in 1 + int(phase >= 2):
		_at(i * 1.75, func(hero: Node2D) -> void: _swing_now(hero, 192.0, 0.62, CLAW_WARN))
		_heavy(i * 1.75 + CLAW_WARN)
	_until(1.7 + 1.75 * int(phase >= 2))


## The light in his chest, from which everything he throws comes.
func core() -> Vector2:
	return Vector2(position.x, maxf(position.y - 58.0 * SIZE + _depth, 22.0))


func _fan(hero: Node2D, count: int, spread: float, pace: float, share := 0.6) -> void:
	var from := core()
	var aim := from.direction_to(ahead(hero, from.distance_to(hero.position) / pace * 0.8) + Vector2(0, -6))
	for i in count:
		shoot.emit(projectile(), from, aim.rotated((i - (count - 1) / 2.0) * spread), pace, damage * share, "")
	Sound.play("bossattack")


func _volley(times_over: int) -> void:
	act("shoot")
	for i in times_over:
		_at(0.65 + i * 0.32, func(hero: Node2D) -> void: _fan(hero, 5 + i % 2, 0.22, 135.0))
	_until(2.0)


## Six at a time, round and round, with the gaps turning.
func _burst() -> void:
	act("ult")
	for i in 14:
		_at(0.65 + i * 0.16, func(_h: Node2D) -> void:
			var from := core()
			for n in 6:
				shoot.emit(projectile(), from, Vector2.from_angle(TAU * n / 6.0 + i * 0.21), 92.0, damage * 0.5, "")
			if i % 3 == 0:
				Sound.play("bossattack"))
	_until(3.4)


## Every other square of the floor burns; then the others do.
func _pillars(rounds: int) -> void:
	act("ult")
	for i in rounds:
		_at(0.35 + i * 1.15, func(_h: Node2D) -> void:
			Sound.play("magic")
			for x in 9:
				for y in 5:
					if (x + y + i) % 2 == 0:
						_omen("pillar", Vector2(48 + x * 48, 64 + y * 46), 0.8))
	_until(0.35 + rounds * 1.15 + 0.6)


func _halo(inwards: bool) -> void:
	act("sweep" if phase <= 2 else "ult")
	_at(0.25, func(hero: Node2D) -> void:
		Sound.play("magic")
		var where := meet(hero, 1.2) if inwards else position + Vector2(0, -26)
		_omen("halo-in" if inwards else "halo-out", where, 0.8, {"scale": Vector2.ONE * (1.0 if inwards else 1.8), "rotation": randf() * TAU}))
	_until(2.1)


func _halos() -> void:
	act("ult")
	for i in 3:
		_at(0.25 + i * 0.95, func(hero: Node2D) -> void:
			Sound.play("magic")
			var inwards := i == 1
			_omen("halo-in" if inwards else "halo-out", meet(hero, 1.0) if inwards else position + Vector2(0, -26), 0.8,
				{"scale": Vector2.ONE * (1.0 if inwards else 1.8), "rotation": randf() * TAU}))
	_until(3.6)


## Blades fall under the feet, and where the feet are going.
func _feathers(count: int) -> void:
	act("shoot")
	for i in count:
		_at(0.4 + i * 0.2, func(hero: Node2D) -> void:
			_omen("feather", meet(hero, 1.0, i), 0.7)
			for n in 2:
				_omen("feather", _somewhere(), 0.7))
	_until(0.4 + count * 0.2 + 0.7)


func _somewhere() -> Vector2:
	var inside := field.grow(-14)
	return inside.position + Vector2(randf(), randf()) * inside.size


func _rain() -> void:
	act("sweep")
	for i in 16:
		_at(0.8 + i * 0.13, func(hero: Node2D) -> void:
			_omen("feather", meet(hero, 1.0, i), 0.7)
			for n in 3:
				_omen("feather", _somewhere(), 0.7))
	_until(3.7)


## The ring comes off its head and goes round: close to it or far from it, never between.
func _scythe() -> void:
	act("sweep")
	_tell({"kind": "ring", "position": position, "radius": 236.0, "inner": 84.0, "fill": 1.4 / tempo, "damage": damage})
	_at(1.2, func(_h: Node2D) -> void: Sound.play("sword"))
	_heavy(1.4)
	_until(2.3)


func _cuts(which: Array) -> void:
	act("cut" if phase >= 3 else "atk")
	for i in which.size():
		_at(0.2 + i * 1.35, func(_h: Node2D) -> void:
			_omen(which[i], Vector2(240, 144), 0.85, {"flipped": randf() < 0.5, "sound": "sword"}))
	_until(0.2 + which.size() * 1.35 + 0.8)


## Through a rift and out of another beside the hero, claws first.
func _blinks(count: int) -> void:
	const BEAT := 1.95
	for i in count:
		var begins := i * BEAT
		_at(begins, func(_h: Node2D) -> void:
			act("blink")
			Sound.play("teleport"))
		_at(begins + 0.33, func(hero: Node2D) -> void:
			var side := -1.0 if hero.position.x > 240 else 1.0
			position = (ahead(hero, 0.4) + Vector2(side * 100, 6)).clamp(Vector2(116, 140), Vector2(364, 226)))
		_at(begins + 0.7, func(hero: Node2D) -> void: _swing_now(hero, 176.0, 0.66, 1.0))
		_heavy(begins + 1.7)
	_until(count * BEAT + 0.35)


## Hands out of the floor: whoever stands still is held.
func _hands() -> void:
	act("ult")
	for i in 9:
		_at(0.35 + i * 0.27, func(hero: Node2D) -> void:
			_omen("grab" if i % 3 != 2 else "slap", meet(hero, 0.8, i), 0.75, {"flipped": randf() < 0.5})
			if i % 2 == 0:
				_omen("grab", _somewhere(), 0.75)
			Sound.play("rockfall"))
	_until(3.7)


## Arms out of both walls, a row at a time, down the hall and up again.
func _arms() -> void:
	act("ult")
	var down := randf() < 0.5
	for i in 7:
		var row := i if down else 6 - i
		_at(0.35 + i * 0.26, func(_h: Node2D) -> void:
			var y := 44.0 + row * 34.0
			_omen("arm", Vector2(16 + 71 * 1.5, y), 0.8, {"scale": Vector2.ONE * 1.5})
			_omen("arm", Vector2(464 - 71 * 1.5, y), 0.8, {"flipped": true, "scale": Vector2.ONE * 1.5})
			if row % 2 == 0:
				_omen("pillar", Vector2(240, y), 0.8))
	_until(3.4)


## The hero's own shade runs through the place where the hero is, and the blade follows it.
func _ghosts() -> void:
	act("recall")
	for i in 4:
		_at(0.5 + i * 0.5, func(hero: Node2D) -> void:
			_omen("ghost", meet(hero, 1.0, i) + Vector2(0, -8), 0.8, {"flipped": _heading.x < 0}))
	_until(3.6)


func _cage() -> void:
	act("sweep")
	for i in 3:
		_at(0.3 + i * 1.15, func(hero: Node2D) -> void:
			Sound.play("rockfall")
			_omen("cage", meet(hero, 0.5, i), 0.9))
	_until(4.4)


func _spiral() -> void:
	act("ult")
	_at(0.2, func(_h: Node2D) -> void:
		Sound.play("magic")
		_omen("spiral", _middle(), 0.6, {"scale": Vector2.ONE * 1.6, "hold": 3.2}))
	for i in 4:
		_at(2.4 + i * 0.7, func(hero: Node2D) -> void: _omen("feather", meet(hero, 0.8, i), 0.6))
	_until(6.0)


## A palm over half of the hall.
func _crush(count: int) -> void:
	act("atk")
	# Held in a list, so that one blow knows where the one before it fell.
	var sides := [false]
	for i in count:
		_at(0.2 + i * 1.7, func(hero: Node2D) -> void:
			# The first comes down on the hero, the rest go from side to side.
			var left: bool = hero.position.x < 240 if i == 0 else not sides[0]
			sides[0] = left
			_omen("crush", Vector2(132 if left else 348, 132), 1.1, {"flipped": not left, "scale": Vector2.ONE * 1.45}))
		_heavy(0.2 + i * 1.7 + 1.35)
	_until(0.2 + count * 1.7 + 0.5)


## Blows from both sides that leave only the middle.
func _mirror() -> void:
	act("ult")
	for i in 2:
		_at(0.2 + i * 1.6, func(_h: Node2D) -> void:
			Sound.play("bossattack")
			_omen("mirror", Vector2(240, 146), 0.9))
	_at(1.5, func(hero: Node2D) -> void: _fan(hero, 3, 0.3, 120.0))
	_until(3.4)
