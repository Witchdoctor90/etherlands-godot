extends AnimatedSprite2D
## A flying shot. Hero shots can pierce, seek, explode or come back.

## Smaller than the hero looks: a near miss is a miss.
const HOSTILE_REACH := 5.0

var velocity: Vector2
var damage: float
var life := 1.2
var pierce := 0
var bounces := 0
var homing := 0.0
var blast := 0.0
var status := ""
var chance := 0.0
var proc := 1.0
var element := ""
## How hard it shoves, as a length for the push given to the enemy.
var force := 1.0
var picture := ""
## Set for boomerangs: the node they fly back to.
var back_to: Node2D
var _hit: Array = []
var _returning := false
var _age := 0.0
var _turn_at := 0.0


## Who fired a hostile shot.
var by := ""


func setup(sprite: String, direction: Vector2, speed: float, amount: float) -> void:
	picture = sprite
	sprite_frames = SpriteLibrary.animations({"idle": sprite})
	play(&"idle")
	velocity = direction * speed
	rotation = direction.angle()
	damage = amount


## The burst of the pack that belongs to this shot, "" when it has none.
func impact_sprite() -> String:
	if not picture.ends_with("-fly"):
		return ""
	var id := picture.trim_suffix("-fly") + "-hit"
	return id if SpriteLibrary.has(id) else ""


## Returns false once the projectile is spent. "on_hit" is called for each enemy struck.
func step(delta: float, enemies: Array, bounds: Rect2, on_hit: Callable) -> bool:
	_age += delta
	if back_to:
		if not _returning and _age > life * 0.45:
			_returning = true
			_hit.clear()
		if _returning:
			velocity = position.direction_to(back_to.position + Vector2(0, -6)) * velocity.length()
			if position.distance_to(back_to.position + Vector2(0, -6)) < 10:
				return false
		rotation += delta * 18
	else:
		life -= delta
		if homing > 0:
			_seek(delta, enemies)
	position += velocity * delta
	for enemy: Node2D in enemies:
		if enemy.is_awake() and enemy.hp > 0 and not _hit.has(enemy) and position.distance_to(enemy.position + Vector2(0, -enemy.radius)) < enemy.radius + 5:
			_hit.append(enemy)
			on_hit.call(self, enemy)
			if pierce <= 0:
				return false
			pierce -= 1
	if back_to:
		return _age < 4.0
	var alive := life > 0 and bounds.has_point(position)
	if not alive and blast > 0:
		on_hit.call(self, null)
	return alive


## Turns back off a wall or the edge of the room; true when it did.
func bounce(room: Node2D, delta: float) -> bool:
	var floor_point := position + Vector2(0, 4)
	var area: Rect2 = room.inner()
	if area.has_point(floor_point) and not room.blocked(floor_point):
		return false
	bounces -= 1
	var back := floor_point - velocity * delta
	# Which of the two moves ran into it decides the side that turns.
	var side: bool = room.blocked(Vector2(floor_point.x, back.y)) or floor_point.x < area.position.x or floor_point.x > area.end.x
	var front: bool = room.blocked(Vector2(back.x, floor_point.y)) or floor_point.y < area.position.y or floor_point.y > area.end.y
	if side or not front:
		velocity.x = -velocity.x
	if front or not side:
		velocity.y = -velocity.y
	position = back - Vector2(0, 4)
	rotation = velocity.angle()
	_hit.clear()
	return true


func step_hostile(delta: float, hero: Node2D, bounds: Rect2) -> bool:
	position += velocity * delta
	life -= delta
	if position.distance_to(hero.position + Vector2(0, -6)) < HOSTILE_REACH:
		hero.hurt(damage, by)
		if status == "slow":
			hero.slow()
		return false
	return life > 0 and bounds.has_point(position)


func _seek(delta: float, enemies: Array) -> void:
	var best := 120.0
	var target: Node2D = null
	for enemy: Node2D in enemies:
		var distance := position.distance_to(enemy.position)
		if enemy.is_awake() and not _hit.has(enemy) and distance < best:
			best = distance
			target = enemy
	if target:
		var wanted := position.direction_to(target.position + Vector2(0, -target.radius))
		velocity = velocity.rotated(clampf(velocity.angle_to(wanted), -homing * delta, homing * delta))
		rotation = velocity.angle()
