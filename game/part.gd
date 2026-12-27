extends "res://game/enemy.gd"
## A piece of a boss that stands on its own: a tentacle, a head, a crystal, a drone.
## While any of them stands the boss is armoured; they fall with it.

signal tell(shape: Dictionary)

## Who has parts. They stand far apart over the whole room: "at" are fixed places
## (shares of the floor), "turn" instead sends them round a wide ring (radians a second).
## "strike" marks the floor under the hero, "shot" fires.
const SPECS := {
	"kraken": {"sprite": "boss-kraken-shard", "name": "tentacle", "count": 2, "at": [Vector2(0.1, 0.55), Vector2(0.9, 0.55)], "attack": "strike", "every": 2.8},
	"hydra": {"sprite": "boss-hydra-shard", "name": "head", "count": 2, "at": [Vector2(0.14, 0.24), Vector2(0.86, 0.8)], "attack": "shot", "every": 2.4},
	"golem": {"sprite": "boss-golem-shard", "name": "crystal", "count": 3, "turn": 0.25, "attack": "", "every": 0.0},
	"mech": {"sprite": "tech-drone", "name": "drone", "count": 2, "turn": -0.45, "attack": "shot", "every": 2.0},
}
## The ring of the circling ones, as a share of the floor from its middle.
const RING := Vector2(0.4, 0.37)
## Health of one part, as a share of the boss's.
const HEALTH := 0.18
## Damage a second that counts in full is this share of its health, so no gun
## breaks it in one blow; only OVER_CAP of the rest gets through.
const CAP_SHARE := 0.25
const OVER_CAP := 0.1

var boss: CharacterBody2D
var spec: Dictionary
var _index := 0
var _angle := 0.0
var _wait := 0.0
## Full-strength damage still allowed; refills by CAP_SHARE of the health a second.
var _budget := 0.0


func rise(of: CharacterBody2D, index: int) -> void:
	boss = of
	spec = SPECS[of.id]
	_index = index
	setup("slime")
	hp = of.max_hp * HEALTH
	full_hp = hp
	_budget = full_hp * CAP_SHARE
	damage = of.damage
	radius = 9.0
	_measure()
	remains = ""
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"idle")
	frames.set_animation_speed(&"idle", 6.0)
	# A shard grows out of the floor and sinks back: only its standing frames are looped.
	var standing: Array = [1, 2, 3, 2] if String(spec["sprite"]).ends_with("-shard") else range(int(SpriteLibrary.entry(spec["sprite"])["frames"]))
	for i: int in standing:
		frames.add_frame(&"idle", SpriteLibrary.frame(spec["sprite"], i))
	_sprite.sprite_frames = frames
	_sprite.position.y = -SpriteLibrary.frame(spec["sprite"]).get_height() / 2.0
	_sprite.play(&"idle")
	# A drone flies over everything.
	if of.id == "mech":
		z_index = 1
	_angle = TAU * index / int(spec["count"])
	_wait = 1.2 + index * float(spec["every"]) / int(spec["count"])
	_place(0.0)


func hit(amount: float, push: Vector2) -> bool:
	var full := minf(amount, _budget)
	_budget -= full
	return super(full + (amount - full) * OVER_CAP, push)


func called() -> String:
	return "%s %s" % [boss.called() if is_instance_valid(boss) else "Boss", spec.get("name", "part")]


func _place(delta: float) -> void:
	var floor_rect: Rect2 = room.inner()
	if spec.has("at"):
		if delta == 0.0:
			position = room.free_near(floor_rect.position + floor_rect.size * spec["at"][_index])
		return
	_angle += float(spec["turn"]) * delta
	position = floor_rect.get_center() + Vector2.from_angle(_angle) * floor_rect.size * RING


func step(delta: float, hero: Node2D) -> void:
	if not is_instance_valid(boss):
		return
	var awake := _wake(delta)
	_budget = minf(_budget + full_hp * CAP_SHARE * delta, full_hp * CAP_SHARE)
	_place(delta)
	queue_redraw()
	if not awake:
		return
	var pace := _step_status(delta)
	_knockback = Vector2.ZERO
	pull = Vector2.ZERO
	if pace <= 0 or not hero.is_alive():
		return
	if position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage * 0.6, called())
	if spec["attack"] == "":
		return
	_wait -= delta * pace
	if _wait > 0:
		return
	_wait = float(spec["every"])
	if spec["attack"] == "strike":
		tell.emit({"kind": "circle", "position": hero.position, "radius": 24.0, "fill": 0.9, "damage": damage * 0.6})
	else:
		var from := position + Vector2(0, -10)
		shoot.emit(Data.bosses[boss.id]["projectile"], from, from.direction_to(hero.position + Vector2(0, -8)), 110.0, damage * 0.5, "")


## The cord to the body it belongs to.
func _draw() -> void:
	if is_instance_valid(boss):
		draw_dashed_line(Vector2(0, -8), boss.position - position + Vector2(0, -boss.radius), Color(0.68, 0.96, 1.0, 0.35), 1.0, 4.0)
