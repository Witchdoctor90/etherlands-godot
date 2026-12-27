extends "res://game/enemy.gd"
## A straw foe of the training room: it stands, takes everything and counts it.

## More than any single blow takes, so that it never falls.
const HEALTH := 100000.0

## Damage since this was last read.
var taken := 0.0


func stand(at: Vector2) -> void:
	setup("slime")
	hp = HEALTH
	full_hp = HEALTH
	radius = 9.0
	_measure()
	damage = 0.0
	_sprite.sprite_frames = SpriteLibrary.animations({"idle": "pr-dummy-idle", "hit": "pr-dummy-hit"}, ["hit"])
	_sprite.position.y = -SpriteLibrary.frame("pr-dummy-idle").get_height() / 2.0
	_sprite.play(&"idle")
	_spawn_left = 0.01
	position = at


## Nothing moves it: not a shove, a wind, a hole, nor a stun.
func step(delta: float, _hero: Node2D) -> void:
	if not _wake(delta):
		return
	_step_status(delta)
	_knockback = Vector2.ZERO
	pull = Vector2.ZERO
	velocity = Vector2.ZERO
	if hp < HEALTH:
		# It rocks when struck; a burn alone does not keep it rocking.
		if HEALTH - hp >= 1.0 and _sprite.animation != &"hit":
			_sprite.play(&"hit")
			_sprite.animation_finished.connect(_sprite.play.bind(&"idle"), CONNECT_ONE_SHOT)
		taken += HEALTH - hp
		hp = HEALTH
