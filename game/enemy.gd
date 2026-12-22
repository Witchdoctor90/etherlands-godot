extends CharacterBody2D
## One enemy; how it moves and attacks is the "behaviour" column of data/enemies.csv.

signal shoot(sprite: String, from: Vector2, direction: Vector2, speed: float, damage: float, status: String)
signal summon(id: String, at: Vector2)

const Status := preload("res://game/status.gd")
const SPAWN_TIME := 0.7

## The room it fights in, for walking around walls.
var room: Node2D
var hp: float
var damage: float
var speed: float
var cost: int
var radius := 5.0
var is_boss := false
## Sprite left on the floor after death.
var remains := ""
var status := Status.new()
## Row of data/enemies.csv (or bosses.csv).
var id := ""
var _row: Dictionary = {}
var _spawn_left := SPAWN_TIME
var _flash := 0.0
var _knockback := Vector2.ZERO
var _timer := 1.0
var _charge := Vector2.ZERO
var _charge_left := 0.0
var _turn := 1.0
var _sprite := AnimatedSprite2D.new()
var _marker := AnimatedSprite2D.new()
var _status_icon := AnimatedSprite2D.new()


func setup(enemy_id: String, health_scale := 1.0, damage_scale := 1.0) -> void:
	id = enemy_id
	_row = Data.enemies[id]
	hp = _row["hp"] * health_scale
	damage = _row["damage"] * damage_scale
	speed = _row["speed"]
	cost = int(_row["cost"])
	radius = SpriteLibrary.entry(id)["width"] / 3.2
	_timer = 0.8 + randf()
	_turn = 1.0 if randf() < 0.5 else -1.0
	remains = _row["remains"]
	var animations := {"idle": id}
	if _row["cast"] != "":
		animations["cast"] = _row["cast"]
	build(animations, -radius)


func build(animations: Dictionary, height: float) -> void:
	_sprite.sprite_frames = SpriteLibrary.animations(animations)
	_sprite.position.y = height
	_sprite.play(&"idle")
	_sprite.visible = false
	add_child(_sprite)
	_status_icon.position.y = height - radius - 6
	_status_icon.visible = false
	add_child(_status_icon)
	# Warning circle before the enemy appears.
	_marker.sprite_frames = SpriteLibrary.animations({"idle": "fx-circle"})
	_marker.play(&"idle")
	add_child(_marker)
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = radius
	add_child(shape)
	collision_layer = 0
	collision_mask = 1


func is_awake() -> bool:
	return _spawn_left <= 0


## Returns true when this hit killed it.
func hit(amount: float, push: Vector2) -> bool:
	if hp <= 0:
		return false
	hp -= amount * (1.0 + status.total("vulnerable"))
	_flash = 0.08
	if not is_boss:
		_knockback = push * 90
	return hp <= 0


## Bosses cannot be locked in place; a stun only slows them.
func afflict(id: String) -> void:
	if is_boss and Data.statuses[id]["stun"] > 0:
		id = "slow"
	status.add(id)


## Counts down the warning circle; true once the enemy is in play.
func _wake(delta: float) -> bool:
	if _spawn_left <= 0:
		return true
	_spawn_left -= delta
	if _spawn_left <= 0:
		_marker.queue_free()
		_sprite.visible = true
		collision_layer = 4
		collision_mask = 5
	return false


## Damage over time and the status picture; returns how fast time runs for this enemy.
func _step_status(delta: float) -> float:
	var burnt := status.step(delta)
	if burnt > 0:
		hp -= burnt
	var shown := ""
	for id: String in status.active:
		shown = Data.statuses[id]["fx"]
	_status_icon.visible = not shown.is_empty()
	if not shown.is_empty() and _status_icon.get_meta(&"fx", "") != shown:
		_status_icon.set_meta(&"fx", shown)
		_status_icon.sprite_frames = SpriteLibrary.animations({"idle": shown})
		_status_icon.play(&"idle")
	_flash -= delta
	_sprite.modulate = Color(4, 4, 4) if _flash > 0 else Color.WHITE
	_sprite.speed_scale = 0.0 if status.total("stun") > 0 else 1.0
	return 0.0 if status.total("stun") > 0 else 1.0 - status.total("slow")


func step(delta: float, hero: Node2D) -> void:
	if not _wake(delta):
		return
	var pace := _step_status(delta)
	var wanted := _think(delta * pace, hero) * pace if hero.is_alive() else Vector2.ZERO
	if room and wanted != Vector2.ZERO and not room.walks(position, hero.position):
		wanted = room.way(position, hero.position) * wanted.length()
	if _sprite.sprite_frames.has_animation(&"cast"):
		_sprite.play(&"cast" if _timer < 0.45 else &"idle")
	velocity = wanted + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, delta * 500)
	_sprite.flip_h = hero.position.x < position.x
	move_and_slide()
	if pace > 0 and position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage)


## Returns the velocity this enemy wants and performs its attack when the timer is up.
func _think(delta: float, hero: Node2D) -> Vector2:
	var to_hero := position.direction_to(hero.position)
	var distance := position.distance_to(hero.position)
	var ready := false
	_timer -= delta
	if _timer <= 0 and _row["cooldown"] > 0:
		_timer = _row["cooldown"]
		ready = true
	var warning: bool = _row["cooldown"] > 0 and _timer < 0.45
	match _row["behaviour"]:
		"orbit":
			# Circles the hero and dives in at the end of every cycle.
			if _timer < 0.9:
				return to_hero * speed * 1.4
			return (to_hero.orthogonal() * _turn + to_hero * signf(distance - 55)).normalized() * speed
		"shoot":
			if ready:
				# From the muzzle to the chest, or the small hitbox is never met.
				_fire((position + Vector2(0, -radius)).direction_to(hero.position + Vector2(0, -6)), 110.0)
			if warning:
				_sprite.modulate = Color(1.8, 1.2, 0.6)
				return Vector2.ZERO
			if distance > 110:
				return to_hero * speed
			return -to_hero * speed if distance < 70 else to_hero.orthogonal() * _turn * speed * 0.6
		"turret":
			if ready:
				for i in 6:
					_fire(Vector2.from_angle(TAU * i / 6), 70.0)
			if warning:
				_sprite.modulate = Color(1.8, 1.2, 0.6)
			return Vector2.ZERO
		"charge":
			if ready:
				_charge = to_hero * 170
				_charge_left = 0.45
			if _charge_left > 0:
				_charge_left -= delta
				return _charge
			if warning:
				_sprite.modulate = Color(1.8, 1.2, 0.6)
				return Vector2.ZERO
		"slam":
			if ready and distance < 60:
				for i in 10:
					_fire(Vector2.from_angle(TAU * i / 10), 65.0)
			if warning and distance < 80:
				_sprite.modulate = Color(1.8, 1.2, 0.6)
				return Vector2.ZERO
		"explode":
			if distance < radius + 12:
				for i in 8:
					_fire(Vector2.from_angle(TAU * i / 8), 90.0)
				hero.hurt(damage)
				hp = 0
		"summon":
			if ready:
				summon.emit(_row["extra"], position)
			return -to_hero * speed if distance < 90 else Vector2.ZERO
	return to_hero * speed


func _fire(direction: Vector2, shot_speed: float) -> void:
	if String(_row.get("projectile", "")).contains("dark"):
		Sound.play("dark")
	var sprite: String = _row["projectile"] if _row["projectile"] != "" else "proj-e-rock-fly"
	shoot.emit(sprite, position + Vector2(0, -radius), direction, shot_speed, damage, _row["status"])
