extends AnimatedSprite2D

var velocity: Vector2
var damage: float
var life := 1.2


func setup(sprite: String, direction: Vector2, speed: float, amount: float) -> void:
	sprite_frames = SpriteLibrary.animations({"idle": sprite})
	play(&"idle")
	velocity = direction * speed
	rotation = direction.angle()
	damage = amount


## Returns false once the projectile is spent.
func step(delta: float, enemies: Array, bounds: Rect2) -> bool:
	position += velocity * delta
	life -= delta
	for enemy: Node2D in enemies:
		if enemy.is_awake() and enemy.hp > 0 and position.distance_to(enemy.position + Vector2(0, -enemy.radius)) < enemy.radius + 5:
			enemy.hit(damage, velocity.normalized())
			return false
	return life > 0 and bounds.has_point(position)


func step_hostile(delta: float, hero: Node2D, bounds: Rect2) -> bool:
	position += velocity * delta
	life -= delta
	if position.distance_to(hero.position + Vector2(0, -6)) < 8:
		hero.hurt(damage)
		return false
	return life > 0 and bounds.has_point(position)
