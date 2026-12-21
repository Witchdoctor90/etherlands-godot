extends CharacterBody2D

const SPAWN_TIME := 0.7

var hp: float
var damage: float
var speed: float
var cost: int
var _spawn_left := SPAWN_TIME
var _flash := 0.0
var _knockback := Vector2.ZERO
var _sprite := AnimatedSprite2D.new()
var _marker := AnimatedSprite2D.new()


func setup(id: String) -> void:
	var row: Dictionary = Data.enemies[id]
	hp = row["hp"]
	damage = row["damage"]
	speed = row["speed"]
	cost = int(row["cost"])
	_sprite.sprite_frames = SpriteLibrary.animations({"idle": id})
	_sprite.position.y = -5
	_sprite.play(&"idle")
	_sprite.visible = false
	add_child(_sprite)
	# Warning circle before the enemy appears.
	_marker.sprite_frames = SpriteLibrary.animations({"idle": "fx-circle"})
	_marker.play(&"idle")
	add_child(_marker)
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 5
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


func step(delta: float, hero: Node2D) -> void:
	if _spawn_left > 0:
		_spawn_left -= delta
		if _spawn_left <= 0:
			_marker.queue_free()
			_sprite.visible = true
			collision_layer = 4
			collision_mask = 5
		return
	_flash -= delta
	_sprite.modulate = Color(4, 4, 4) if _flash > 0 else Color.WHITE
	var chase := position.direction_to(hero.position) * speed if hero.is_alive() else Vector2.ZERO
	velocity = chase + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, delta * 500)
	_sprite.flip_h = chase.x < 0
	move_and_slide()
	if position.distance_to(hero.position) < 11:
		hero.hurt(damage)
