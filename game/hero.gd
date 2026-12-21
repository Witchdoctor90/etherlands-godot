extends CharacterBody2D

signal died

const DODGE_TIME := 0.25
const DODGE_COOLDOWN := 0.9
const RANGE := 190.0

var hp: float
var max_hp: float
var speed: float
var weapon: Dictionary
var aim := Vector2.RIGHT
var _dodge_left := 0.0
var _cooldown := 0.0
var _hurt_left := 0.0
var _shot_left := 0.0
var _dodge_direction := Vector2.RIGHT
var _sprite := AnimatedSprite2D.new()
var _gun := Sprite2D.new()


func setup(id: String) -> void:
	var row: Dictionary = Data.heroes[id]
	max_hp = row["hp"]
	hp = max_hp
	speed = row["speed"]
	var prefix := "hero-%s-" % id
	_sprite.sprite_frames = SpriteLibrary.animations(
		{"idle": prefix + "idle", "run": prefix + "run", "dodge": prefix + "dodge", "death": prefix + "death"},
		["dodge", "death"])
	_sprite.position.y = -8
	_sprite.play(&"idle")
	add_child(_sprite)
	equip(row["weapon"])
	_gun.scale = Vector2(0.75, 0.75)
	add_child(_gun)
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 5
	add_child(shape)
	collision_layer = 2
	collision_mask = 1


func equip(id: String) -> void:
	weapon = Data.weapon(id)
	_gun.texture = SpriteLibrary.frame(id)


func is_alive() -> bool:
	return hp > 0


func dodge(direction: Vector2) -> void:
	if not is_alive() or _cooldown > 0:
		return
	_dodge_direction = direction.normalized() if direction != Vector2.ZERO else aim
	_dodge_left = DODGE_TIME
	_cooldown = DODGE_COOLDOWN
	_sprite.play(&"dodge")


func hurt(amount: float) -> void:
	if not is_alive() or _dodge_left > 0 or _hurt_left > 0:
		return
	hp = maxf(hp - amount, 0)
	_hurt_left = 0.6
	if hp == 0:
		_gun.hide()
		_sprite.modulate = Color.WHITE
		_sprite.play(&"death")
		died.emit()


func revive() -> void:
	hp = max_hp * 0.5
	_hurt_left = 2.0
	_gun.show()
	_sprite.play(&"idle")


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)


## Moves, aims at the closest enemy and returns true when a shot should be fired.
func step(delta: float, direction: Vector2, enemies: Array) -> bool:
	if not is_alive():
		return false
	_cooldown -= delta
	_hurt_left -= delta
	_shot_left -= delta
	_dodge_left -= delta
	velocity = _dodge_direction * speed * 2.8 if _dodge_left > 0 else direction * speed
	move_and_slide()
	_sprite.modulate = Color(1, 0.45, 0.45) if _hurt_left > 0.4 else Color.WHITE
	if _dodge_left <= 0:
		_sprite.play(&"run" if direction != Vector2.ZERO else &"idle")
	var target: Node2D = null
	var best := RANGE
	for enemy: Node2D in enemies:
		var distance := position.distance_to(enemy.position)
		if distance < best and enemy.is_awake():
			best = distance
			target = enemy
	if target:
		aim = position.direction_to(target.position)
	elif direction != Vector2.ZERO:
		aim = direction.normalized()
	_sprite.flip_h = aim.x < 0
	_gun.position = Vector2(0, -6) + aim * 8
	_gun.rotation = aim.angle()
	_gun.flip_v = aim.x < 0
	if target == null or _dodge_left > 0 or _shot_left > 0:
		return false
	_shot_left = 1.0 / weapon["rate"]
	return true
