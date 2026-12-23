extends CharacterBody2D
## One enemy; how it moves and attacks is the "behaviour" column of data/enemies.csv.

const Rim := preload("res://game/rim.gd")
const Reactions := preload("res://game/reactions.gd")
signal shoot(sprite: String, from: Vector2, direction: Vector2, speed: float, damage: float, status: String)
signal summon(id: String, at: Vector2)

const Status := preload("res://game/status.gd")
const SPAWN_TIME := 0.7
## How long before an attack its warning shows.
const WIND_UP := 0.45
const CHARGE_SPEED := 170.0
const CHARGE_TIME := 0.45
## How far the first shot of a shooter goes wide, in radians.
const WARNING_SHOT := 0.3
## Below this share of health an ordinary enemy dies at once.
const FINISH := 0.04
## A shove this fast (shotguns, hammers, a dash strike) hurts when it ends in something solid.
const SLAM_SPEED := 145.0
## Damage a second while the fire mark is on; a real burn takes its place, they do not add up.
const FIRE_MARK_DPS := 2.0

## What makes an elite: the colour of its ring.
const TRAITS := {"shield": Color(0.35, 0.75, 1.0), "blast": Color(1.0, 0.35, 0.25), "medic": Color(0.4, 1.0, 0.45),
	"swift": Color(1.0, 0.85, 0.25)}
const ELITE_HEALTH := 2.2
const ELITE_DAMAGE := 1.15
## The share of an elite's health its shield soaks up.
const ELITE_SHIELD := 0.6

## "" for an ordinary enemy, or a key of TRAITS.
var elite := ""
## Speed lines behind a swift elite.
var _trail: AnimatedSprite2D
var shield := 0.0
## Seconds until a medic mends those around it again.
var mend_wait := 2.0
## Where it has just been thrown into something solid; INF when it has not.
var slammed := Vector2.INF
## Where it has just been shoved into a hole; INF when it has not.
var fell := Vector2.INF
## The last solid floor under it.
var footing := Vector2.ZERO
## A shove this fast carries a foe over the edge.
const FALL_SPEED := 80.0
## These are in the air already.
const FLOATS: Array[String] = ["bat", "cave-bat", "cave-batking", "ghost", "lib-ghost", "eyeball", "void-eye", "void-shade",
	"imp", "lava-imp", "wisp", "tech-drone", "garden-bee", "skullfly"]
## The element on it, waiting for a second one.
var aura := ""
var aura_left := 0.0
var react_wait := 0.0
## Asks the room whether another attack may start now.
var may_attack := Callable()
## False while the enemy is off the screen: it does not attack from there.
var seen := true
## The first shot misses on purpose; true once it has been fired.
var warned := false
var full_hp := 0.0
var _committed := false
var _aimed := Vector2.ZERO
var _fuse := -1.0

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
## The drag of a tornado for the next step; bosses stand their ground.
var pull := Vector2.ZERO
var _timer := 1.0
var _charge := Vector2.ZERO
var _charge_left := 0.0
var _turn := 1.0
var _sprite := AnimatedSprite2D.new()
var _marker := AnimatedSprite2D.new()
var _status_icon := AnimatedSprite2D.new()


## The name a player knows this one by.
func called() -> String:
	return String(id).replace("-", " ").capitalize()


func setup(enemy_id: String, health_scale := 1.0, damage_scale := 1.0) -> void:
	id = enemy_id
	_row = Data.enemies[id]
	hp = _row["hp"] * health_scale
	full_hp = hp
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


## Turns a freshly set up enemy into an elite one.
func make_elite(kind: String) -> void:
	elite = kind
	hp *= ELITE_HEALTH
	full_hp = hp
	damage *= ELITE_DAMAGE
	cost += 3
	radius *= 1.2
	_sprite.scale = Vector2(1.25, 1.25)
	_sprite.position.y = -radius
	match kind:
		"shield":
			shield = hp * ELITE_SHIELD
		"swift":
			speed *= 1.6
			_trail = AnimatedSprite2D.new()
			_trail.sprite_frames = SpriteLibrary.animations({"idle": "fx-elite-haste"})
			_trail.play(&"idle")
			add_child(_trail)
			# The row is shared by all of its kind.
			_row = _row.duplicate()
			_row["cooldown"] *= 0.65


func build(animations: Dictionary, height: float) -> void:
	_sprite.sprite_frames = SpriteLibrary.animations(animations)
	Rim.dress(_sprite)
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


## The frame it shows right now.
func picture() -> Texture2D:
	return _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)


## Returns true when this hit killed it.
func hit(amount: float, push: Vector2) -> bool:
	if hp <= 0:
		return false
	var blow: float = amount * (1.0 + status.total("vulnerable"))
	_flash = 0.08
	if shield > 0:
		var soaked := minf(blow, shield)
		shield -= soaked
		blow -= soaked
		queue_redraw()
		if shield <= 0:
			Sound.play("block")
	hp -= blow
	if not is_boss:
		# A lighter hit does not cancel the shove of a heavy one.
		if push.length() * 90 >= _knockback.length():
			_knockback = push * 90
		if hp > 0 and hp < full_hp * FINISH:
			hp = 0
	return hp <= 0


## Marks the enemy with an element; returns the reaction it sets off, "" for none.
func touch(element: String) -> String:
	if not Reactions.reacts(element):
		return ""
	var reaction := Reactions.pair(aura, element)
	if reaction != "":
		if react_wait > 0:
			return ""
		aura = ""
		status.active.erase("wet")
		react_wait = Reactions.COOLDOWN
		queue_redraw()
		return reaction
	aura = element
	aura_left = Reactions.AURA_TIME
	if element == "water":
		status.add("wet")
	else:
		status.active.erase("wet")
	queue_redraw()
	return ""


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
		queue_redraw()
	return false


## Damage over time and the status picture; returns how fast time runs for this enemy.
func _step_status(delta: float) -> float:
	react_wait -= delta
	if aura != "":
		aura_left -= delta
		if aura_left <= 0:
			aura = ""
			queue_redraw()
	var burnt := status.step(delta)
	if aura == "fire" and not status.active.has("burn"):
		burnt += FIRE_MARK_DPS * delta
	if burnt > 0:
		hp -= burnt
	var shown := ""
	for id: String in status.active:
		shown = Data.statuses[id]["fx"]
	if shown.is_empty() and aura == "fire":
		shown = Data.statuses["burn"]["fx"]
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
	# Whoever the wind holds cannot walk away from it.
	velocity = (Vector2.ZERO if pull != Vector2.ZERO else wanted) + _knockback + pull
	var shove := (_knockback + pull).length()
	var grounded: bool = room != null and not is_boss and not id in FLOATS
	# Nobody steps off an edge of their own accord.
	if grounded and shove < FALL_SPEED and not room.pit(position) and room.pit(position + velocity * delta * 2):
		velocity = Vector2.ZERO
	pull = Vector2.ZERO
	_knockback = _knockback.move_toward(Vector2.ZERO, delta * 500)
	_sprite.flip_h = hero.position.x < position.x
	if _trail:
		_trail.visible = velocity.length() > 8.0
		_trail.flip_h = velocity.x < 0
		_trail.position = Vector2(signf(-velocity.x) * (radius + 8), -radius)
	var thrown := _knockback
	move_and_slide()
	_feel_slam(thrown)
	if grounded:
		if not room.pit(position):
			footing = position
		elif shove >= FALL_SPEED and footing != Vector2.ZERO:
			fell = position
			position = footing
			_knockback = Vector2.ZERO
	if pace > 0 and position.distance_to(hero.position) < radius + 6:
		hero.hurt(damage, called())


## A wall, a crate or a barrel stops a hard shove; another body does not count.
func _feel_slam(thrown: Vector2) -> void:
	if thrown.length() < SLAM_SPEED:
		return
	for i in get_slide_collision_count():
		var met := get_slide_collision(i)
		if met.get_collider() is CharacterBody2D or thrown.dot(-met.get_normal()) < SLAM_SPEED * 0.6:
			continue
		slammed = met.get_position() - met.get_normal() * 3.0
		_knockback = Vector2.ZERO
		return


## Which of the two kinds of attack this enemy queues for, "" for none.
func group() -> String:
	return {"shoot": "shots", "turret": "shots", "slam": "shots", "charge": "rush"}.get(_row.get("behaviour", ""), "")


## True from the warning of an attack until it is over.
func busy() -> bool:
	return is_awake() and (_committed or _charge_left > 0)


## Returns the velocity this enemy wants and performs its attack when the timer is up.
func _think(delta: float, hero: Node2D) -> Vector2:
	var to_hero := position.direction_to(hero.position)
	var distance := position.distance_to(hero.position)
	var ready := false
	_timer -= delta
	_queue(to_hero, distance)
	if _timer <= 0 and _row["cooldown"] > 0:
		_timer = _row["cooldown"]
		ready = true
	var warning: bool = _row["cooldown"] > 0 and _timer < WIND_UP
	if ready:
		_committed = false
	match _row["behaviour"]:
		"orbit":
			# Circles the hero and dives in at the end of every cycle.
			if _timer < 0.9:
				return to_hero * speed * 1.4
			return (to_hero.orthogonal() * _turn + to_hero * signf(distance - 55)).normalized() * speed
		"shoot":
			if ready:
				# From the muzzle to the chest, or the small hitbox is never met.
				var line := (position + Vector2(0, -radius)).direction_to(hero.position + Vector2(0, -6))
				if not warned:
					warned = true
					line = line.rotated(WARNING_SHOT * _turn)
				_fire(line, 110.0)
			if warning:
				_sprite.modulate = Color(1.8, 1.2, 0.6)
				return Vector2.ZERO
			# Off the screen it comes closer before anything else.
			if distance > 110 or not seen:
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
				# It runs where the line showed, not where the hero is now.
				_charge = (_aimed if _aimed != Vector2.ZERO else to_hero) * CHARGE_SPEED
				_charge_left = CHARGE_TIME
				_aimed = Vector2.ZERO
			queue_redraw()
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
			if _fuse < 0 and distance < radius + 12:
				_fuse = WIND_UP
				Sound.play("click")
			if _fuse >= 0:
				_fuse -= delta
				_sprite.modulate = Color(3, 2, 1) if fmod(_fuse + 1.0, 0.12) > 0.06 else Color.WHITE
				if _fuse <= 0:
					for i in 8:
						_fire(Vector2.from_angle(TAU * i / 8), 90.0)
					if distance < radius + 24:
						hero.hurt(damage, called())
					hp = 0
				return Vector2.ZERO
		"summon":
			if ready:
				summon.emit(_row["extra"], position)
			return -to_hero * speed if distance < 90 else Vector2.ZERO
	return to_hero * speed


## An attack starts its warning only from the screen and when few others are attacking.
func _queue(to_hero: Vector2, distance: float) -> void:
	if _committed or _row["cooldown"] <= 0 or _timer >= WIND_UP or group() == "":
		return
	if _row["behaviour"] == "slam" and distance >= 80:
		return
	if not seen or may_attack.is_valid() and not may_attack.call(self):
		_timer = WIND_UP + 0.2
		return
	_committed = true
	if _row["behaviour"] == "charge":
		_aimed = to_hero


## The element it carries, and the path of a rush that is about to happen.
func _draw() -> void:
	if elite != "" and is_awake():
		draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius + 5, Color(TRAITS[elite], 0.25))
		draw_arc(Vector2.ZERO, radius + 5, 0, TAU, 32, TRAITS[elite], 2.0)
		draw_set_transform(Vector2.ZERO)
		if shield > 0:
			var size := radius * 2.0
			draw_texture_rect(SpriteLibrary.frame("fx-boss-shield", 0), Rect2(Vector2(-size, -radius - size), Vector2(size, size) * 2),
				false, Color(1, 1, 1, 0.55))
	if aura != "":
		draw_texture(SpriteLibrary.frame("fx-mark-" + aura), Vector2(-radius - 8, -radius * 2 - 6))
	if _aimed != Vector2.ZERO:
		var from := Vector2(0, -radius * 0.5)
		var length := CHARGE_SPEED * CHARGE_TIME
		var step := int(Time.get_ticks_msec() / 80) % 4
		draw_set_transform(from, _aimed.angle())
		var at := 0.0
		while at < length - 16.0:
			draw_texture(SpriteLibrary.frame("fx-dash-line", step), Vector2(at, -4), Color(1, 1, 1, 0.75))
			at += 16.0
		draw_texture(SpriteLibrary.frame("fx-dash-line-end", step), Vector2(at, -8), Color(1, 1, 1, 0.85))
		draw_set_transform(Vector2.ZERO)


func _fire(direction: Vector2, shot_speed: float) -> void:
	if String(_row.get("projectile", "")).contains("dark"):
		Sound.play("dark")
	var sprite: String = _row["projectile"] if _row["projectile"] != "" else "proj-e-rock-fly"
	shoot.emit(sprite, position + Vector2(0, -radius), direction, shot_speed, damage, _row["status"])
