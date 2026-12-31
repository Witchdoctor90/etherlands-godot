extends "res://game/enemy.gd"
## A hand or an eye of the guard, which fights while the rest of him is away. It has a little life of
## its own, and he feels most of what is done to it. Hands strike where the hero goes and stay there
## for a while, to be struck back; eyes hang in one place and look.

## It has been broken by the hero.
signal broken(limb: Node2D)

const Omen := preload("res://game/omen.gd")

## blow: the kind of game/omen.gd it strikes with; stand: the frames of that strip it waits in; dive:
## those it leaves by; canvas: the middle of the drawing from its place on the floor, unscaled.
const KINDS := {
	"hand": {"blow": "grab", "stand": [5, 6, 7, 6], "dive": [8, 9], "scale": 1.6, "life": 0.03, "radius": 14.0, "chest": 18.0, "girth": 17.0, "top": 92.0},
	"talon": {"blow": "talon", "stand": [7, 8, 9, 10], "dive": [11, 12, 13, 14], "scale": 1.25, "life": 0.042, "radius": 30.0, "chest": 18.0, "girth": 32.0, "top": 104.0},
	"arm": {"blow": "arm", "stand": [5, 6, 7, 6], "dive": [8, 9], "scale": 1.6, "life": 0.032, "radius": 15.0, "chest": 8.0, "girth": 18.0, "top": 34.0},
	"reach": {"blow": "reach", "stand": [5, 6, 7, 6], "dive": [8, 9], "scale": 1.6, "life": 0.032, "radius": 15.0, "chest": 10.0, "girth": 18.0, "top": 34.0},
	"eye": {"sprite": "bg-rift-eye", "open": [0, 2, 3, 4, 6], "life": 0.045, "radius": 26.0, "chest": 18.0, "girth": 34.0, "top": 70.0, "scale": 0.9, "every": 3.4},
	"rift": {"sprite": "fx-blink-rift", "open": [0, 1, 2, 3], "life": 0.036, "radius": 18.0, "chest": 18.0, "girth": 22.0, "top": 112.0, "scale": 0.9, "every": 2.7},
}
## The frames of the great eye that look left, down and right.
const LOOKS := [16, 8, 12]
## Seconds a hand stays where it has struck, form by form.
const STAYS: Array[float] = [3.0, 2.6, 2.3, 2.0]
## From the crater of a slap to the middle of what it strikes, unscaled.
const SLAP := 52.0
const SLAP_REACH := 60.0
const RIM := Color(1.0, 0.5, 0.82)
const BURST := 0.45

var guard: Node2D
var max_hp := 1.0
var kind := "hand"
## What the finale lends it: lays a blow and gives it back, and tells the floor it may use.
var lay := Callable()
var field := Callable()
## True while a blow with a rule of its own is on: two riddles at once are none.
var hush := Callable()
## "wait", "strike", "stand", "slap", "dive", "broken", "gone".
var state := "wait"
## He is coming, or the scene has changed: it leaves as soon as it can.
var leaving := false
var _row_of: Dictionary
var _index := 0
var _left := 0.0
var _time := 0.0
var _blow: Node2D
var _slapped := false
var _side := 1.0
var _strip := ""
var _bar := Node2D.new()
var _attack := 1.2


func setup_limb(what: String, of: Node2D, index: int) -> void:
	kind = what
	guard = of
	_index = index
	id = "final-" + what
	_row_of = KINDS[what]
	is_boss = true
	max_hp = of.max_hp * _row_of["life"]
	hp = max_hp
	full_hp = max_hp
	damage = of.damage
	radius = _row_of["radius"]
	chest = _row_of["chest"]
	girth = _row_of["girth"]
	top = _row_of["top"]
	_spawn_left = 0.0
	_left = 0.15 + index * 0.75
	_side = 1.0 if index % 2 == 0 else -1.0
	collision_layer = 0
	collision_mask = 0
	var map := {}
	for sprite: String in _sheets():
		map[sprite] = sprite
	_sprite.sprite_frames = SpriteLibrary.animations(map)
	_sprite.animation = _sheets()[0]
	Rim.dress(_sprite, RIM)
	_sprite.scale = Vector2.ONE * _row_of["scale"]
	_sprite.visible = false
	add_child(_sprite)
	_status_icon.position.y = -top - 12.0
	_status_icon.visible = false
	add_child(_status_icon)
	_bar.z_index = 5
	_bar.draw.connect(_draw_bar)
	add_child(_bar)


static func sheets() -> Array:
	return ["fx-hands-floor", "fx-hands-slap", "fx-hands-wall", "fx-hands-wall-top", "fx-ui-hand-tell", "fx-ui-hand-hit", "fx-ui-hand-hold", "fx-ui-hand-out",
		"bg-rift-eye", "fx-blink-rift"]


func _sheets() -> Array:
	match kind:
		"hand": return ["fx-hands-floor", "fx-hands-slap"]
		"talon": return ["fx-ui-hand-tell", "fx-ui-hand-hit", "fx-ui-hand-hold", "fx-ui-hand-out"]
		"arm": return ["fx-hands-wall"]
		"reach": return ["fx-hands-wall-top"]
	return [_row_of["sprite"]]


func called() -> String:
	return guard.called()


func is_awake() -> bool:
	return state in ["stand", "slap"] and not guard.staged


func guarded() -> bool:
	return false


func hangs() -> bool:
	return kind in ["eye", "rift"]


## What counts of a blow is measured by him: no gun melts his limbs either.
func hit(amount: float, _push: Vector2) -> bool:
	if not is_awake():
		return false
	_flash = 0.08
	_wound(guard.feel(amount * (1.0 + status.total("vulnerable"))))
	return false


func _wound(amount: float) -> void:
	# It never has none at all: whoever has fallen is for the run to bury, and this is no body.
	hp = maxf(hp - amount, 0.01)
	if hp <= 0.02 and state != "broken":
		state = "broken"
		_time = 0.0
		status.active.clear()
		broken.emit(self)


func withdraw() -> void:
	if leaving:
		return
	leaving = true
	if state == "wait":
		state = "gone"
	elif state in ["stand", "slap"]:
		_go_to("dive")


func _go_to(next: String) -> void:
	state = next
	_time = 0.0


func step(delta: float, hero: Node2D) -> void:
	_time += delta
	var before := hp
	_step_status(delta)
	if state in ["stand", "slap"] and hp < before:
		var burnt := before - hp
		hp = before
		guard.lose(burnt)
		_wound(burnt)
	hp = maxf(hp, 0.01)
	if _flash > 0:
		_sprite.modulate = Color(1.9, 1.6, 1.8)
	_bar.queue_redraw()
	match state:
		"wait":
			_sprite.visible = false
			if not hush.call() or leaving:
				_left -= delta * guard.tempo
			if _left <= 0:
				_appear(hero)
		"strike":
			if hangs():
				var frames: Array = _row_of["open"]
				var n := int(_time * 10.0)
				if n >= frames.size():
					_go_to("stand")
				else:
					_show(_row_of["sprite"], frames[n])
			else:
				var now: int = _blow.moment()[1] if is_instance_valid(_blow) else -1
				if now < 0 or now >= _row_of["stand"][0]:
					_go_to("stand")
					_left = STAYS[guard.phase - 1] / guard.tempo
					_slapped = false
				else:
					_show_blow(now)
			if leaving:
				_go_to("dive")
		"stand":
			_stand_there(delta, hero)
		"slap":
			var now: int = _blow.moment()[1] if is_instance_valid(_blow) else -1
			if now < 0 or now > 8:
				_go_to("stand")
			else:
				_show("fx-hands-slap", now)
				_sprite.position = Vector2(_side * (SLAP - 25.0) * _sprite.scale.y, _foot("slap"))
				_sprite.scale.x = _side * _sprite.scale.y
		"dive":
			var frames: Array = _row_of["open"].duplicate() if hangs() else _row_of["dive"]
			if hangs():
				frames.reverse()
			var n := int(_time * 12.0)
			if n >= frames.size():
				_left = 0.3
				_go_to("gone" if leaving else "wait")
				_sprite.visible = false
			elif hangs():
				_show(_row_of["sprite"], frames[n])
			else:
				_show_blow(frames[n])
		"broken":
			var done := _time / BURST
			_sprite.modulate = Color(2.4, 1.4, 1.9, 1.0 - done * done)
			_sprite.position.x += sin(_time * 90.0) * 2.0
			_sprite.scale.y = absf(_row_of["scale"]) * (1.0 - 0.35 * done)
			if done >= 1.0:
				_go_to("gone")
				_sprite.visible = false


func _stand_there(delta: float, hero: Node2D) -> void:
	if hangs():
		_watch(delta, hero)
		return
	var frames: Array = _row_of["stand"]
	_show_blow(frames[int(_time * 5.0) % frames.size()])
	_left -= delta
	if _left <= 0 or leaving:
		_go_to("dive")
		return
	# Whoever stands beside a hand is slapped by it, once.
	var off := hero.position - position
	var reach: float = SLAP * _sprite.scale.y
	if kind == "hand" and not _slapped and not hush.call() and _time > 0.5 and hero.is_alive() and absf(off.y) < 26 and absf(off.x) < reach + 26 and absf(off.x) > 14:
		_slapped = true
		_side = signf(off.x)
		_blow = lay.call({"kind": "slap", "position": position + Vector2(_side * reach, 0), "damage": damage * 0.75, "tempo": guard.tempo,
			"flipped": _side < 0, "scale": Vector2.ONE * _sprite.scale.y, "quiet": true, "sound": "bonehand"})
		_left = maxf(_left, 1.6)
		_go_to("slap")


## An eye hangs where it is, follows the hero, and strikes with what it sees.
func _watch(delta: float, hero: Node2D) -> void:
	if leaving:
		_go_to("dive")
		return
	if kind == "eye":
		var off := hero.position.x - position.x
		_show("bg-rift-eye", LOOKS[0 if off < -50 else 2 if off > 50 else 1])
	else:
		_show("fx-blink-rift", 3 + int(_time * 3.0) % 2)
	_sprite.position.y += sin(_time * 2.2) * 2.0
	if guard.bodiless:
		# The place grows smaller, and it comes along.
		var here: Rect2 = field.call()
		position = position.move_toward(Vector2(here.get_center().x, here.position.y + 34.0), delta * 30.0)
	if not hero.is_alive():
		return
	if hush.call():
		_attack = maxf(_attack, 0.8)
		return
	_attack -= delta * guard.tempo
	if _attack > 0:
		return
	_attack = _row_of["every"] - 0.25 * guard.phase
	var from := position + Vector2(0, -12)
	if kind == "eye":
		Sound.play("gaze")
		var goal: Vector2 = guard.meet(hero, 1.0)
		var spin := 0.0 if guard.phase < 3 else 0.3 * (1.0 if randf() < 0.5 else -1.0)
		guard._tell({"kind": "beam", "position": from, "direction": from.direction_to(goal), "length": 460.0, "width": 28.0, "fill": 1.05 / guard.tempo,
			"life": 0.45, "spin": spin, "damage": damage * 0.95})
	else:
		Sound.play("bossattack")
		var aim := from.direction_to(guard.meet(hero, 0.7) + Vector2(0, -6))
		var count: int = 3 if guard.phase < 3 else 5
		for i in count:
			shoot.emit(guard.projectile(), from, aim.rotated((i - (count - 1) / 2.0) * 0.26), 110.0, damage * 0.6, "")


## Finds its place, and strikes there first.
func _appear(hero: Node2D) -> void:
	if leaving:
		state = "gone"
		return
	_go_to("strike")
	var here: Rect2 = field.call()
	if hangs():
		var x := here.get_center().x if guard.bodiless else clampf(hero.position.x + _side * 95.0, here.position.x + 70.0, here.end.x - 70.0)
		position = Vector2(x, here.position.y + (46.0 if kind == "eye" else 72.0))
		Sound.play("eyeopen" if kind == "eye" else "riftopen")
		return
	# The first where the hero goes, the next to one side: together they close a way, not all of them.
	var goal: Vector2 = guard.meet(hero, 0.8)
	if _index % 2 == 1:
		goal += Vector2.from_angle(randf() * TAU) * 74.0
	var large: float = _row_of["scale"]
	var at := Vector2.ZERO
	match kind:
		"hand", "talon":
			var edge := 24.0 if kind == "hand" else 52.0
			at = goal.clamp(here.position + Vector2(edge, 26), here.end - Vector2(edge, 14))
			if guard.room:
				at = guard.room.free_near(at)
			position = at
		"arm":
			_side = -1.0 if hero.position.x > 240 else 1.0
			var y := clampf(goal.y, here.position.y + 24.0, here.end.y - 20.0)
			at = Vector2(here.position.x + 71.0 * large if _side > 0 else here.end.x - 71.0 * large, y)
			position = at + Vector2(_side * 36.0 * large, 8)
		"reach":
			at = Vector2(clampf(goal.x, here.position.x + 24.0, here.end.x - 24.0), here.position.y + 71.0 * large)
			position = at + Vector2(0, 38.0 * large)
	_blow = lay.call({"kind": _row_of["blow"], "position": at, "damage": damage * 0.95, "tempo": guard.tempo, "flipped": kind == "arm" and _side < 0,
		"scale": Vector2.ONE * large, "quiet": true, "sound": "bonehand"})


func _show(sprite: String, frame: int) -> void:
	_sprite.visible = true
	if _sprite.animation != sprite:
		_sprite.animation = sprite
	_sprite.frame = frame
	_sprite.scale = Vector2.ONE * _row_of["scale"]
	_sprite.position = Vector2(0, -14.0 if kind == "eye" else 14.0 - 64.0 * _row_of["scale"])


## A frame of the strip it strikes with, put where the blow is.
func _show_blow(frame: int) -> void:
	var row: Dictionary = Omen.KINDS[_row_of["blow"]]
	var now := Omen.strip(row, frame)
	_show(now[0], now[1])
	var large: float = _row_of["scale"]
	match kind:
		"hand", "talon":
			_sprite.position = Vector2(0, _foot(_row_of["blow"]))
		"arm":
			_sprite.position = Vector2(-_side * 36.0 * large, -8)
			_sprite.scale.x = _side * large
		"reach":
			_sprite.position = Vector2(0, -38.0 * large)


## The middle of a drawing whose foot is so far under its place.
func _foot(blow: String) -> float:
	var row: Dictionary = Omen.KINDS[blow]
	return (float(row["foot"]) - float(SpriteLibrary.entry(row["sprite"])["height"]) / 2.0) * _sprite.scale.y


## What is left of it, small, by the place where it can be struck.
func _draw_bar() -> void:
	if not is_awake():
		return
	var wide := 30.0
	var area := Rect2(-wide / 2.0, 12.0 if kind in ["hand", "talon"] else 14.0, wide, 3.0)
	_bar.draw_rect(area.grow(1), Color("0b0816"))
	_bar.draw_rect(Rect2(area.position, Vector2(ceilf(wide * hp / max_hp), 3.0)), Color("ff4d8d"))
	_bar.draw_rect(Rect2(area.position, Vector2(ceilf(wide * hp / max_hp), 1.0)), Color("ffc2dc"))
