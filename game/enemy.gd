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
## The rest between two attacks, as a share of what the table says.
const BUSY := 0.8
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
## What it takes up on the floor: walls, holes and other foes meet this.
var radius := 5.0
## Where a shot aims, how wide it is to hit there and how tall it stands, over its place on the floor.
var chest := 5.0
var girth := 5.0
var top := 10.0
## True for one drawn off the floor: it casts a shadow.
var _aloft := false
var is_boss := false
## Sprite left on the floor after death.
var remains := ""
var status := Status.new()
## How far the feet of a sprite are from the bottom of its canvas, in its own pixels, and below its place on the floor.
const SOLE := 8.0
const STEP := 3.0
## A flier hangs this far off the floor, however high it is drawn.
const HOVER := 5.0
## No shot has to be aimed higher than this, or a foe right in front could not be met.
const HIGH := 18.0
## The tint of a warning; the raised arm says the rest.
const GLOW := Color(1.35, 1.12, 0.8)
## A ring of shots flies at the height of the hero's chest, or it would pass overhead.
const LOW := Vector2(0, -6)
const SMALL := 5.0
const LARGE := 7.5
## How long a blow is seen, and the least time between two flinches.
const BLOW := 0.36
const FLINCH := 0.2
const FLINCH_WAIT := 0.6
## What the body is about to do or does: "windup", "attack" or nothing.
var _doing := ""
var _blow_left := 0.0
var _flinch := 0.0
## Row of data/enemies.csv (or bosses.csv).
var id := ""
var _row: Dictionary = {}
var _spawn_left := SPAWN_TIME
var _flash := 0.0
var _knockback := Vector2.ZERO
## The nudge of those standing in the same place, for the next step.
var spread := Vector2.ZERO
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
	_timer = 0.8 + randf()
	_turn = 1.0 if randf() < 0.5 else -1.0
	remains = _row["remains"]
	radius = LARGE if _row["cost"] >= 6 else SMALL
	build(strips(id), 0.0)
	for animation: StringName in [&"windup", &"attack", &"hit"]:
		if _sprite.sprite_frames.has_animation(animation):
			_sprite.sprite_frames.set_animation_loop(animation, false)
	_sprite.frame = randi() % _sprite.sprite_frames.get_frame_count(&"idle")
	_stand()


## The sheets of a foe that stands: animation -> sprite id. Not every one can walk or strike.
static func strips(kind: String) -> Dictionary:
	var map := {"idle": kind}
	for animation: String in ["move", "windup", "attack", "hit"]:
		var sprite := "%s-%s" % [kind.trim_suffix("-idle"), animation]
		if SpriteLibrary.has(sprite):
			map[animation] = sprite
	return map


static func fall(kind: String) -> String:
	return kind.trim_suffix("-idle") + "-death"


## Height of the middle of the canvas over the floor when the feet are where they are drawn.
static func lift(kind: String, large := 1.0) -> float:
	var data := SpriteLibrary.entry(kind)
	return STEP + (SOLE / float(data.get("density", 1.0)) - float(data["height"]) / 2.0) * large


## Puts the sprite on its feet and measures it.
func _stand() -> void:
	var large := _sprite.scale.y
	var body := SpriteLibrary.body(id)
	_sprite.position.y = lift(id, large)
	var gap := -(_sprite.position.y + body.end.y * large)
	_aloft = gap > HOVER / 2.0
	if gap > HOVER:
		_sprite.position.y += gap - HOVER
	top = -(_sprite.position.y + body.position.y * large)
	chest = clampf(top - body.size.y * large / 2.0, radius, HIGH)
	girth = clampf(body.size.x * large * 0.3, radius, radius * 1.7)
	_status_icon.position.y = -top - 6.0


## For what is not a drawn foe: a body as tall as it is wide.
func _measure() -> void:
	_aloft = false
	chest = radius
	girth = radius
	top = radius * 2.0


## Where its shots leave from: the place marked on the art, unless that is inside a wall.
func muzzle() -> Vector2:
	var data := SpriteLibrary.entry(id)
	var centre := position + Vector2(0, -chest)
	if not data.has("muzzle"):
		return centre
	var at := (Vector2(data["muzzle"][0], data["muzzle"][1]) / float(data.get("density", 1.0)) - Vector2(data["width"], data["height"]) / 2.0) * _sprite.scale
	if _sprite.flip_h:
		at.x = -at.x
	if room and not room.walks(position, position + Vector2(at.x, 0)):
		return centre
	return position + _sprite.position + at


## Shows what it is doing; feet keep pace with the floor.
func _act_out(delta: float) -> void:
	_blow_left -= delta
	_flinch -= delta
	var pace := velocity.length()
	var wanted := &"attack" if _blow_left > 0 or _charge_left > 0 else &"windup" if _doing == "windup" else &"hit" if _flinch > FLINCH_WAIT - FLINCH else &"move" if pace > 5.0 else &"idle"
	var frames := _sprite.sprite_frames
	if not frames.has_animation(wanted):
		wanted = &"move" if pace > 5.0 and frames.has_animation(&"move") else &"idle"
	if _sprite.animation != wanted:
		_sprite.play(wanted)
	if status.total("stun") > 0:
		return
	_sprite.speed_scale = 1.0
	if wanted == &"move":
		var walk := SpriteLibrary.entry(id.trim_suffix("-idle") + "-move")
		var stride := float(walk.get("stride", 0.0)) / float(walk.get("density", 1.0))
		if stride > 0:
			var turn := frames.get_frame_count(&"move") / frames.get_animation_speed(&"move")
			_sprite.speed_scale = clampf(pace * turn / (stride * _sprite.scale.x), 0.4, 2.2)


func _strike() -> void:
	_blow_left = BLOW
	_doing = ""
	if _sprite.sprite_frames.has_animation(&"attack"):
		_sprite.play(&"attack")
		_sprite.set_frame_and_progress(0, 0.0)


## Turns a freshly set up enemy into an elite one.
func make_elite(kind: String) -> void:
	elite = kind
	hp *= ELITE_HEALTH
	full_hp = hp
	damage *= ELITE_DAMAGE
	cost += 3
	radius *= 1.2
	_sprite.scale = Vector2(1.25, 1.25)
	_stand()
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
	if _flinch <= 0:
		_flinch = FLINCH_WAIT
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
	_doing = ""
	var wanted := _think(delta * pace, hero) * pace if hero.is_alive() else Vector2.ZERO
	if room and wanted != Vector2.ZERO and not room.walks(position, hero.position):
		wanted = room.way(position, hero.position) * wanted.length()
	# Whoever has reached the hero stands beside it, not on it.
	if _charge_left <= 0 and position.distance_to(hero.position) < radius + 4 and wanted.dot(position.direction_to(hero.position)) > 0:
		wanted = Vector2.ZERO
	# Whoever the wind holds cannot walk away from it.
	velocity = (Vector2.ZERO if pull != Vector2.ZERO else wanted) + _knockback + pull + spread * pace
	var shove := (_knockback + pull).length()
	var grounded: bool = room != null and not is_boss and not id in FLOATS
	# Nobody steps off an edge of their own accord.
	if grounded and shove < FALL_SPEED and not room.pit(position) and room.pit(position + velocity * delta * 2):
		velocity = Vector2.ZERO
	pull = Vector2.ZERO
	spread = Vector2.ZERO
	_knockback = _knockback.move_toward(Vector2.ZERO, delta * 500)
	# In a rush it looks where it runs, not at whoever has stepped aside.
	_sprite.flip_h = _charge.x < 0 if _charge_left > 0 else hero.position.x < position.x
	# A large body lets the hero behind it be seen.
	if radius >= LARGE:
		var offset := hero.position - position
		var behind: bool = offset.y <= 1.0 and offset.y > 12.0 - top and absf(offset.x) < girth + 6.0
		_sprite.self_modulate.a = move_toward(_sprite.self_modulate.a, 0.45 if behind else 1.0, delta * 4.0)
	if _trail:
		_trail.visible = velocity.length() > 8.0
		_trail.flip_h = velocity.x < 0
		_trail.position = Vector2(signf(-velocity.x) * (girth + 8), -chest)
	var thrown := _knockback
	var walk := velocity
	move_and_slide()
	velocity = walk if wanted != Vector2.ZERO else Vector2.ZERO
	_stay_in()
	_act_out(delta)
	_feel_slam(thrown)
	if grounded:
		if not room.pit(position):
			footing = position
		elif shove >= FALL_SPEED and footing != Vector2.ZERO:
			fell = position
			position = footing
			_knockback = Vector2.ZERO
	if pace > 0 and position.distance_to(hero.position) < radius + 6:
		if _row["cooldown"] <= 0 and _blow_left <= -0.4 and _fuse < 0:
			_strike()
		hero.hurt(damage, called())


## A crowd or a hard shove can press a small body into a wall, where no shot reaches it and
## the room would stay locked for good.
func _stay_in() -> void:
	if room == null:
		return
	var area: Rect2 = room.inner().grow(-3)
	position = position.clamp(area.position, area.end)
	if room.blocked(position):
		position = room.free_near(position)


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
		_timer = _row["cooldown"] * BUSY
		ready = true
	var warning: bool = _row["cooldown"] > 0 and _timer < WIND_UP
	if ready:
		_committed = false
		if _row["behaviour"] != "orbit" and (_row["behaviour"] != "slam" or distance < 60):
			_strike()
	match _row["behaviour"]:
		"orbit":
			# Circles the hero and dives in at the end of every cycle.
			if _timer < 0.9:
				_doing = "windup"
				if _timer < 0.9 - WIND_UP and _blow_left <= 0:
					_strike()
				return to_hero * speed * 1.4
			return (to_hero.orthogonal() * _turn + to_hero * signf(distance - 55)).normalized() * speed
		"shoot":
			if ready:
				# From the muzzle to the chest, or the small hitbox is never met.
				_sprite.flip_h = to_hero.x < 0
				var from := muzzle()
				var line := from.direction_to(hero.position + Vector2(0, -6))
				if not warned:
					warned = true
					line = line.rotated(WARNING_SHOT * _turn)
				_fire(line, 110.0, from)
			if warning:
				_doing = "windup"
				_sprite.modulate = GLOW
				return Vector2.ZERO
			# Off the screen it comes closer before anything else.
			if distance > 110 or not seen:
				return to_hero * speed
			return -to_hero * speed if distance < 70 else to_hero.orthogonal() * _turn * speed * 0.6
		"turret":
			if ready:
				for i in 6:
					_fire(Vector2.from_angle(TAU * i / 6), 70.0, position + LOW)
			if warning:
				_doing = "windup"
				_sprite.modulate = GLOW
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
				_doing = "windup"
				_sprite.modulate = GLOW
				return Vector2.ZERO
		"slam":
			if ready and distance < 60:
				for i in 10:
					_fire(Vector2.from_angle(TAU * i / 10), 65.0, position + LOW)
			if warning and distance < 80:
				_doing = "windup"
				_sprite.modulate = GLOW
				return Vector2.ZERO
		"explode":
			if _fuse < 0 and distance < radius + 12:
				_fuse = WIND_UP
				Sound.play("click")
			if _fuse >= 0:
				_doing = "windup"
				_fuse -= delta
				_sprite.modulate = Color(3, 2, 1) if fmod(_fuse + 1.0, 0.12) > 0.06 else Color.WHITE
				if _fuse <= 0:
					for i in 8:
						_fire(Vector2.from_angle(TAU * i / 8), 90.0, position + LOW)
					if distance < radius + 24:
						hero.hurt(damage, called())
					hp = 0
				return Vector2.ZERO
		"summon":
			if ready:
				summon.emit(_row["extra"], position)
			if warning:
				_doing = "windup"
				return Vector2.ZERO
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
	if _aloft and is_awake():
		draw_set_transform(Vector2(0, STEP), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, girth, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO)
	if elite != "" and is_awake():
		draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius + 5, Color(TRAITS[elite], 0.25))
		draw_arc(Vector2.ZERO, radius + 5, 0, TAU, 32, TRAITS[elite], 2.0)
		draw_set_transform(Vector2.ZERO)
		if shield > 0:
			var size := maxf(top * 0.62, girth * 1.4)
			draw_texture_rect(SpriteLibrary.frame("fx-boss-shield", 0), Rect2(Vector2(-size, -top / 2.0 - size), Vector2(size, size) * 2),
				false, Color(1, 1, 1, 0.55))
	if aura != "":
		draw_texture(SpriteLibrary.frame("fx-mark-" + aura), Vector2(-radius - 8, -top - 6))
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


func _fire(direction: Vector2, shot_speed: float, from := Vector2.INF) -> void:
	if String(_row.get("projectile", "")).contains("dark"):
		Sound.play("dark")
	var sprite: String = _row["projectile"] if _row["projectile"] != "" else "proj-e-rock-fly"
	shoot.emit(sprite, from if from != Vector2.INF else position + Vector2(0, -chest), direction, shot_speed, damage, _row["status"])
