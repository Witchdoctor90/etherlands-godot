extends "res://game/enemy.gd"
## Mini-boss and boss: chases, warns with a flash, then charges or throws a ring of shots.

signal shoot(sprite: String, from: Vector2, direction: Vector2, speed: float, damage: float)

const WARNING := 0.6

var max_hp: float
var title: String
var _kind: String
var _timer := 1.5
var _attack := 0
var _charge := Vector2.ZERO
var _charge_left := 0.0
var _animations := {}


func setup_boss(kind: String, health: float, damage_scale: float) -> void:
	_kind = kind
	max_hp = health
	hp = health
	cost = 30 if kind == "bear" else 10
	if kind == "bear":
		title = "CAVE BEAR"
		damage = 20 * damage_scale
		speed = 24
		radius = 18
		_animations = {"idle": "boss-bear-idle", "move": "boss-bear-idle", "attack": "boss-bear-atk", "enrage": "boss-bear-enrage"}
	else:
		title = "CAVE BRUTE"
		damage = 15 * damage_scale
		speed = 32
		radius = 10
		_animations = {"idle": "mini-cave-idle", "move": "mini-cave-move", "attack": "mini-cave-attack"}
	build(_animations, -radius)


func step(delta: float, hero: Node2D) -> void:
	if not _wake(delta):
		return
	_flash -= delta
	_timer -= delta
	var enraged := hp < max_hp * 0.35
	var warning := _timer < WARNING
	_sprite.modulate = Color(4, 4, 4) if _flash > 0 else Color(1.8, 1.2, 0.6) if warning and fmod(_timer, 0.2) > 0.1 else Color.WHITE
	if _charge_left > 0:
		_charge_left -= delta
		velocity = _charge
	elif warning or not hero.is_alive():
		velocity = Vector2.ZERO
	else:
		velocity = position.direction_to(hero.position) * speed * (1.5 if enraged else 1.0)
	_sprite.flip_h = hero.position.x < position.x
	move_and_slide()
	var wanted := "attack" if warning or _charge_left > 0 else "enrage" if enraged and _animations.has("enrage") else "move"
	_sprite.play(wanted)
	if position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage)
	if _timer <= 0 and hero.is_alive():
		_act(hero, enraged)
		_timer = 1.7 if enraged else 2.6


func _act(hero: Node2D, enraged: bool) -> void:
	_attack += 1
	var from := position + Vector2(0, -radius)
	var aim := from.direction_to(hero.position + Vector2(0, -6))
	var shot := "boss-bear-proj" if _kind == "bear" else "bolt-fire"
	if _attack % 2 == 0:
		var count := (14 if enraged else 10) if _kind == "bear" else 8
		for i in count:
			shoot.emit(shot, from, Vector2.from_angle(TAU * i / count + _attack * 0.2), 85.0, damage * 0.6)
	elif _kind == "bear":
		for i in 3:
			shoot.emit(shot, from, aim.rotated((i - 1) * 0.25), 130.0, damage * 0.7)
	else:
		_charge = aim * 170
		_charge_left = 0.45
