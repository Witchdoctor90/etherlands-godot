extends "res://game/enemy.gd"
## Mini-boss and boss: warns with a flash, then uses the next move listed in data/bosses.csv.

signal roared(boss: Node2D)
signal slam(sprite: String, where: Vector2, reach: float)

const WARNING := 0.6

var max_hp: float
var title: String
var _boss: Dictionary
var _moves: PackedStringArray
var _attack := 0
var _pose := "shoot"
var _roared := false
var _roar_left := 0.0
var _hit_left := 0.0
var _health := 0.0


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
	var animations := {}
	for column: String in ["idle", "move", "attack", "shoot", "roar", "rage_idle", "rage_move", "rage_attack", "ult", "hit"]:
		if _boss[column] != "":
			animations[column] = _boss[column]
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
		var toward: Vector2 = position.direction_to(hero.position) if not room or room.walks(position, hero.position) else room.way(position, hero.position)
		velocity = toward * speed * (1.5 if enraged else 1.0)
	velocity *= pace
	_sprite.flip_h = hero.position.x < position.x
	move_and_slide()
	_roar_left -= delta
	if enraged and not _roared:
		_roared = true
		_roar_left = 0.9
		roared.emit(self)
		Sound.play("roar")
	var wanted := "attack" if _charge_left > 0 else _pose if warning else "move"
	_hit_left -= delta
	if hp < _health and _sprite.sprite_frames.has_animation("hit"):
		_hit_left = 0.12
	_health = hp
	if _hit_left > 0 and not warning:
		wanted = "hit"
	if _roar_left > 0:
		wanted = "roar"
	elif enraged:
		wanted = {"attack": "rage_attack", "shoot": "ult", "move": "rage_move"}.get(wanted, wanted)
	if not _sprite.sprite_frames.has_animation(wanted):
		wanted = "idle"
	_sprite.play(wanted)
	# No attack comes from off the screen.
	if _timer <= 0 and not seen:
		_timer = WARNING + 0.2
	if pace > 0 and position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage)
	if _timer <= 0 and hero.is_alive():
		_act(hero, enraged)
		_pose = "shoot" if _moves[_attack % _moves.size()] in ["ring", "aimed"] else "attack"
		_timer = 1.7 if enraged else 2.6


func _act(hero: Node2D, enraged: bool) -> void:
	var move := _moves[_attack % _moves.size()]
	_attack += 1
	Sound.play("summon" if move == "summon" else "bossattack")
	var from := position + Vector2(0, -radius)
	var aim := from.direction_to(hero.position + Vector2(0, -6))
	var shot: String = _boss["projectile"]
	# The lich raises a spike under the hero, and slams the ground when enraged.
	if _boss["id"] == "lich":
		slam.emit("boss-lich-rslam" if enraged else "boss-lich-spike", position if enraged else hero.position,
			radius + 30.0 if enraged else 12.0)
	match move:
		"ring":
			# An enraged boss fills the ring with its stronger projectile.
			if enraged and _boss["ult_projectile"] != "":
				shot = _boss["ult_projectile"]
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
				summon.emit(_boss["helper"], position + Vector2(side, 0))
