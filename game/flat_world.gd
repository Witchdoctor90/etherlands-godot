extends Node2D
## A place seen from the side, laid over the hall while the guard has the game broken: the way to
## him, the ruins of the HUD, the fall. It draws everything itself, in a picture 270 high; the
## finale gives it the stick and the jump and listens for the end.

const Meta := preload("res://game/meta.gd")
const Skins := preload("res://game/skins.gd")
const HEIGHT := 270.0
const WIDTH := 480.0

var run: Node
## Set by the finale before each step.
var stick := Vector2.ZERO
## Seen for the first time, or known already.
var fresh := true
## How much of the world shows to each side of the 480 the art was drawn for.
var spare := 0.0
var time := 0.0
var done := false
var damage := 20.0
var hero_at := Vector2.ZERO
var facing := 1.0
var _pose := "idle"
var _pose_time := 0.0
var _shake := 0.0
var _force := 2.0
## A stop of time: everything holds its breath for a moment.
var _still := 0.0
## Dust and splinters: [place, speed, seconds left, size, colour, weight].
var _bits: Array = []


func begin() -> void:
	pass


## True until it is over.
func step(delta: float) -> bool:
	time += delta
	_pose_time += delta
	_shake = maxf(_shake - delta, 0.0)
	if _still > 0:
		_still -= delta
		time -= delta
		queue_redraw()
		return true
	run.hero().cool(delta)
	_step_bits(delta)
	if run.hero().is_alive():
		_live(delta)
	queue_redraw()
	return not done


func _live(_delta: float) -> void:
	pass


func jump() -> void:
	pass


func pose(name: String) -> void:
	if _pose != name:
		_pose = name
		_pose_time = 0.0


## A blow that a dash does not dodge: there is no dash here.
func hurt(share: float) -> bool:
	var hero: Node2D = run.hero()
	var before: float = hero.hp
	hero.hurt(damage * share, "Guard of the Heart")
	if hero.hp < before:
		quake(0.25, 3.0)
		_still = 0.07
	return hero.hp < before


func quake(seconds: float, force: float) -> void:
	if _shake <= 0 or force >= _force:
		_force = force
	_shake = maxf(_shake, seconds)


func strew(count: int, at: Vector2, towards: Vector2, spread: float, colors: Array, weight := 500.0) -> void:
	for i in count:
		if _bits.size() > 140:
			return
		_bits.append([at + Vector2(randf_range(-spread, spread) * 0.12, 0), towards + Vector2(randf_range(-spread, spread), randf_range(-spread, spread) * 0.7),
			randf_range(0.25, 0.7), [1.0, 1.0, 2.0, 3.0][randi() % 4], colors[randi() % colors.size()], weight])


func _step_bits(delta: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var bit: Array = _bits[i]
		bit[2] -= delta
		if bit[2] <= 0:
			_bits.remove_at(i)
			continue
		bit[1].y += bit[5] * delta
		bit[0] += bit[1] * delta


# --- drawing ---

func put(sprite: String, at: Vector2, age := 0.0, tint := Color.WHITE, once := false) -> void:
	var data := SpriteLibrary.entry(sprite)
	var count := int(data["frames"])
	var frame := int(age * float(data["fps"]))
	if once and frame >= count:
		return
	frame_of(sprite, frame % count, at, tint)


## One frame with its middle at the point.
func frame_of(sprite: String, frame: int, at: Vector2, tint := Color.WHITE, large := 1.0, turn := 0.0, mirror := false) -> void:
	var picture := SpriteLibrary.frame(sprite, frame)
	draw_set_transform(at, turn, Vector2(-large if mirror else large, large))
	draw_texture(picture, -picture.get_size() / 2.0, tint)
	draw_set_transform(Vector2.ZERO)


## A picture as wide as the screen of the art, again and again to both sides.
func tile(sprite: String, frame: int, shift := 0.0, tint := Color.WHITE, top := 0.0) -> void:
	var picture := SpriteLibrary.frame(sprite, frame)
	var wide := float(picture.get_width())
	var x := -spare - fposmod(-spare + shift, wide)
	while x < WIDTH + spare:
		draw_texture(picture, Vector2(x, top), tint)
		x += wide


func now(sprite: String, age: float) -> int:
	var data := SpriteLibrary.entry(sprite)
	return int(age * float(data["fps"])) % int(data["frames"])


func draw_bits() -> void:
	for bit: Array in _bits:
		var wide: float = bit[3] if bit[2] > 0.15 else 1.0
		draw_rect(Rect2((bit[0] as Vector2).round(), Vector2(wide, wide)), bit[4])


## A part of a frame, with its middle at the point.
func piece_of(sprite: String, frame: int, part: Rect2, at: Vector2, turn := 0.0, tint := Color.WHITE, large := 1.0) -> void:
	draw_set_transform(at, turn, Vector2(large, large))
	draw_texture_rect_region(SpriteLibrary.frame(sprite, frame), Rect2(-part.size / 2.0, part.size), part, tint)
	draw_set_transform(Vector2.ZERO)


var _hero_place := Transform2D.IDENTITY


## The hero with the feet at hero_at; "side-idle" and the like are armed strips. "press" flattens or
## stretches from the feet up, "turn" is round the middle of the body.
func draw_hero(large := 4.0 / 3.0, press := Vector2.ONE, turn := 0.0) -> void:
	var hero: Node2D = run.hero()
	var id := Skins.strip(hero.id, _pose)
	var data := SpriteLibrary.entry(id)
	var count := int(data["frames"])
	var frame := int(_pose_time * float(data["fps"]))
	frame = frame % count if _pose in ["side-idle", "side-run", "air", "fall", "fall-lean", "ledge"] else mini(frame, count - 1)
	var tint := Color.WHITE
	if hero._hurt_left > 0.4:
		tint = Color(1, 0.45, 0.45)
	elif hero._hurt_left > 0 and fmod(hero._hurt_left, 0.16) > 0.08:
		tint.a = 0.35
	var picture := SpriteLibrary.frame(id, frame)
	var size := Vector2(-large if facing < 0 else large, large) * press
	_hero_place = Transform2D(turn, size, 0.0, hero_at + Vector2(0, -22.0 * large * press.y))
	draw_set_transform_matrix(_hero_place)
	draw_texture(picture, -picture.get_size() / 2.0, tint)
	if "-skin-" in id:
		_draw_arms(hero, data, frame, tint)
	draw_set_transform(Vector2.ZERO)


## Outfits are drawn with empty hands: the weapon is laid into the near one, and the glow over all.
func _draw_arms(hero: Node2D, data: Dictionary, frame: int, tint: Color) -> void:
	var hands: Array = data.get("hands", [])
	if frame < hands.size():
		var hand: Array = hands[frame][0]
		var at := Vector2(hand[0], hand[1]) / float(data.get("density", 1.0)) - Vector2(data["width"], data["height"]) / 2.0
		var weapon: String = hero.weapon["id"]
		var gun := SpriteLibrary.entry(weapon)
		var grip: Array = gun.get("grip", [])
		var hold := Vector2(gun["width"], gun["height"]) / 2.0
		if grip.size() == 2:
			hold = Vector2(grip[0], grip[1]) / float(gun.get("density", 1.0))
		draw_set_transform_matrix(_hero_place * Transform2D(-0.35, at) * Transform2D().scaled(Vector2.ONE * 0.62))
		draw_texture(SpriteLibrary.frame(weapon), -hold, tint)
		draw_set_transform_matrix(_hero_place)
	var light := Skins.light(String(data["id"]))
	if light != "":
		var glow := SpriteLibrary.frame(light, frame)
		draw_texture(glow, -glow.get_size() / 2.0, tint)


## How far the whole place jerks right now.
func jolt() -> Vector2:
	if _shake <= 0 or not Meta.setting("shake"):
		return Vector2.ZERO
	return Vector2(randf_range(-_force, _force), randf_range(-_force, _force))
