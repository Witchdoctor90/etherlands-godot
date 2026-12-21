extends CharacterBody2D

signal died

const DODGE_TIME := 0.25
const DODGE_COOLDOWN := 0.9
const Talents := preload("res://game/talents.gd")

var id: String
var hp: float
var max_hp: float
var energy: float
var max_energy: float
var speed: float
var armor: float
var crit: float
var lifesteal: float
var weapon: Dictionary
var ability: Dictionary
var ability_wait := 0.0
var aim := Vector2.RIGHT
var target: Node2D
## Damage multiplier from level and talents.
var power := 1.0
var _dodge_left := 0.0
var _cooldown := 0.0
var _hurt_left := 0.0
var _shot_left := 0.0
var _slow_left := 0.0
var _cast_left := 0.0
var _block_wait := 0.0
var _dodge_direction := Vector2.RIGHT
var _sprite := AnimatedSprite2D.new()
var _gun := Sprite2D.new()


func setup(hero_id: String) -> void:
	id = hero_id
	var row: Dictionary = Data.heroes[id]
	ability = Data.abilities[id]
	var level := Talents.level_bonus()
	max_hp = roundf(row["hp"] * (1.0 + level + Talents.total(id, "hp")))
	hp = max_hp
	max_energy = row["energy"] * (1.0 + Talents.total(id, "energy"))
	energy = max_energy
	speed = row["speed"] * (1.0 + Talents.total(id, "speed"))
	armor = row["armor"] + Talents.total(id, "armor")
	crit = row["crit"] + Talents.total(id, "crit") + (0.1 if ability["passive"] == "eagle" else 0.0)
	lifesteal = Talents.total(id, "lifesteal")
	power = 1.0 + level + Talents.total(id, "damage")
	var prefix := "hero-%s-" % id
	_sprite.sprite_frames = SpriteLibrary.animations(
		{"idle": prefix + "idle", "run": prefix + "run", "dodge": prefix + "dodge", "death": prefix + "death", "ability": prefix + "ability"},
		["dodge", "death", "ability"])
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


func equip(weapon_id: String) -> void:
	weapon = Data.weapon(weapon_id)
	_gun.texture = SpriteLibrary.frame(weapon_id)


func is_alive() -> bool:
	return hp > 0


## Current damage multiplier, with the low-health talent.
func strength() -> float:
	return power + (Talents.total(id, "rage") if hp < max_hp * 0.5 else 0.0)


func dodge(direction: Vector2) -> void:
	if not is_alive() or _cooldown > 0:
		return
	_dodge_direction = direction.normalized() if direction != Vector2.ZERO else aim
	_dodge_left = DODGE_TIME
	_cooldown = DODGE_COOLDOWN * (0.65 if ability["passive"] == "nimble" else 1.0)
	_sprite.play(&"dodge")


## Pays for the ability; true when it goes off.
func cast() -> bool:
	if not is_alive() or ability_wait > 0 or energy < ability["cost"]:
		return false
	energy -= ability["cost"]
	ability_wait = ability["cooldown"] * (1.0 - Talents.total(id, "cooldown"))
	_cast_left = 0.4
	_sprite.play(&"ability")
	return true


func blink(offset: Vector2) -> void:
	move_and_collide(offset)
	_hurt_left = maxf(_hurt_left, 0.5)


func slow() -> void:
	_slow_left = 1.5


func hurt(amount: float) -> void:
	if not is_alive() or _dodge_left > 0 or _hurt_left > 0:
		return
	_hurt_left = 0.6
	if _block_wait <= 0 and Talents.total(id, "block") > 0:
		_block_wait = Talents.total(id, "block")
		return
	amount *= 100.0 / (100.0 + armor)
	if ability["passive"] == "iron_will" and hp < max_hp * 0.5:
		amount *= 0.85
	hp = maxf(hp - amount, 0)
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


## Moves, aims at the closest enemy and returns true when the weapon should attack.
func step(delta: float, direction: Vector2, enemies: Array) -> bool:
	if not is_alive():
		return false
	_cooldown -= delta
	_hurt_left -= delta
	_shot_left -= delta
	_dodge_left -= delta
	_slow_left -= delta
	_cast_left -= delta
	_block_wait -= delta
	ability_wait -= delta
	energy = minf(energy + delta * (7.5 if ability["passive"] == "overflow" else 5.0), max_energy)
	heal(Talents.total(id, "regen") * delta)
	var pace := speed * (0.55 if _slow_left > 0 else 1.0)
	velocity = _dodge_direction * speed * 2.8 if _dodge_left > 0 else direction * pace
	move_and_slide()
	_sprite.modulate = Color(1, 0.45, 0.45) if _hurt_left > 0.4 else Color.WHITE
	if _dodge_left <= 0 and _cast_left <= 0:
		_sprite.play(&"run" if direction != Vector2.ZERO else &"idle")
	target = null
	var best := 190.0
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
	# Short weapons wait until the enemy is within their reach.
	if target == null or best > weapon["reach"] + target.radius or _dodge_left > 0 or _shot_left > 0:
		return false
	_shot_left = 1.0 / weapon["rate"]
	return true
