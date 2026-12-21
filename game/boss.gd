extends "res://game/enemy.gd"
## Mini-boss and boss: warns with a flash, then uses the next move listed in data/bosses.csv.

const WARNING := 0.6

var max_hp: float
var title: String
var _boss: Dictionary
var _moves: PackedStringArray
var _attack := 0


func setup_boss(kind: String, health: float, damage_scale: float) -> void:
	_boss = Data.bosses[kind]
	is_boss = true
	max_hp = health
	hp = health
	cost = int(_boss["cost"])
	title = _boss["title"]
	damage = _boss["damage"] * damage_scale
	speed = _boss["speed"]
	radius = _boss["radius"]
	_moves = String(_boss["moves"]).split("|")
	_timer = 1.5
	var animations := {"idle": _boss["idle"], "move": _boss["move"], "attack": _boss["attack"]}
	if _boss["enrage"] != "":
		animations["enrage"] = _boss["enrage"]
	build(animations, -radius)


func step(delta: float, hero: Node2D) -> void:
	if not _wake(delta):
		return
	var pace := _step_status(delta)
	delta *= pace
	_timer -= delta
	var enraged := hp < max_hp * 0.35
	var warning := _timer < WARNING
	if _flash <= 0 and warning and fmod(_timer, 0.2) > 0.1:
		_sprite.modulate = Color(1.8, 1.2, 0.6)
	if _charge_left > 0:
		_charge_left -= delta
		velocity = _charge
	elif warning or not hero.is_alive():
		velocity = Vector2.ZERO
	else:
		velocity = position.direction_to(hero.position) * speed * (1.5 if enraged else 1.0)
	velocity *= pace
	_sprite.flip_h = hero.position.x < position.x
	move_and_slide()
	var wanted := "attack" if warning or _charge_left > 0 else "enrage" if enraged and _sprite.sprite_frames.has_animation(&"enrage") else "move"
	_sprite.play(wanted)
	if pace > 0 and position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage)
	if _timer <= 0 and hero.is_alive():
		_act(hero, enraged)
		_timer = 1.7 if enraged else 2.6


func _act(hero: Node2D, enraged: bool) -> void:
	var move := _moves[_attack % _moves.size()]
	_attack += 1
	var from := position + Vector2(0, -radius)
	var aim := from.direction_to(hero.position + Vector2(0, -6))
	var shot: String = _boss["projectile"]
	match move:
		"ring":
			var count := 14 if enraged else 9
			for i in count:
				shoot.emit(shot, from, Vector2.from_angle(TAU * i / count + _attack * 0.2), 85.0, damage * 0.6, "")
		"aimed":
			var count := 5 if enraged else 3
			for i in count:
				shoot.emit(shot, from, aim.rotated((i - (count - 1) / 2.0) * 0.22), 130.0, damage * 0.7, "")
		"charge":
			_charge = aim * 170
			_charge_left = 0.45
		"summon":
			for side in [-40.0, 40.0]:
				summon.emit("cave-bat", position + Vector2(side, 0))
