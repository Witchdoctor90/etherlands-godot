extends CharacterBody2D

const SPAWN_TIME := 0.7

var hp: float
var damage: float
var speed: float
var cost: int
var radius := 5.0
var _spawn_left := SPAWN_TIME
var _flash := 0.0
var _knockback := Vector2.ZERO
var _sprite := AnimatedSprite2D.new()
var _marker := AnimatedSprite2D.new()


func setup(id: String, health_scale := 1.0, damage_scale := 1.0) -> void:
	var row: Dictionary = Data.enemies[id]
	hp = row["hp"] * health_scale
	damage = row["damage"] * damage_scale
	speed = row["speed"]
	cost = int(row["cost"])
	build({"idle": id}, -5)


func build(animations: Dictionary, height: float) -> void:
	_sprite.sprite_frames = SpriteLibrary.animations(animations)
	_sprite.position.y = height
	_sprite.play(&"idle")
	_sprite.visible = false
	add_child(_sprite)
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
	hp -= amount
	_flash = 0.08
	_knockback = push * 90
	return hp <= 0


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


func step(delta: float, hero: Node2D) -> void:
	if not _wake(delta):
		return
	_flash -= delta
	_sprite.modulate = Color(4, 4, 4) if _flash > 0 else Color.WHITE
	var chase := position.direction_to(hero.position) * speed if hero.is_alive() else Vector2.ZERO
	velocity = chase + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, delta * 500)
	_sprite.flip_h = chase.x < 0
	move_and_slide()
	if position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage)
