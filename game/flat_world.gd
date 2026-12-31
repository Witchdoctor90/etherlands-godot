extends Node2D
## A place seen from the side, laid over the hall while the guard has the game broken: the way to
## him, the ruins of the HUD, the fall. It draws everything itself, in a picture 270 high; the
## finale gives it the stick and the jump and listens for the end.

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


func begin() -> void:
	pass


## True until it is over.
func step(delta: float) -> bool:
	time += delta
	_pose_time += delta
	_shake = maxf(_shake - delta, 0.0)
	run.hero().cool(delta)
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
		_shake = 0.2
	return hero.hp < before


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


## The hero with the feet at hero_at; "side-idle" and the like are armed strips.
func draw_hero(large := 4.0 / 3.0) -> void:
	var hero: Node2D = run.hero()
	var id: String = "hero-%s-%s" % [hero.id, _pose]
	var data := SpriteLibrary.entry(id)
	var count := int(data["frames"])
	var frame := int(_pose_time * float(data["fps"]))
	frame = frame % count if _pose in ["side-idle", "side-run", "air", "fall", "fall-lean", "ledge"] else mini(frame, count - 1)
	var tint := Color.WHITE
	if hero._hurt_left > 0.4:
		tint = Color(1, 0.45, 0.45)
	elif hero._hurt_left > 0 and fmod(hero._hurt_left, 0.16) > 0.08:
		tint.a = 0.35
	frame_of(id, frame, hero_at + Vector2(0, -22.0 * large), tint, large, 0.0, facing < 0)


func jolt() -> Vector2:
	return Vector2(randf_range(-2, 2), randf_range(-2, 2)) if _shake > 0 else Vector2.ZERO
