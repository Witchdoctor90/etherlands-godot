extends AnimatedSprite2D
## One floor trap; "mode" in data/traps.csv says when it bites.

var row: Dictionary
var run: Node
var off := false
var _time := 0.0
var _bitten := false
var _wait := 0.0
var _direction := 1.0
var _acted := false


func setup(owner_run: Node, id: String, where: Vector2, offset_time: float) -> void:
	run = owner_run
	row = Data.traps[id]
	position = where
	_time = offset_time
	sprite_frames = SpriteLibrary.animations({"idle": id})
	animation = &"idle"


func step(delta: float) -> void:
	if off:
		modulate = Color(0.5, 0.5, 0.5)
		frame = 0
		return
	_time += delta
	_wait -= delta
	var hero: Node2D = run.hero()
	var period: float = row["period"]
	var phase := fmod(_time, period) / period
	var count := sprite_frames.get_frame_count(&"idle")
	var touching := hero.position.distance_to(position) < 11 + (8 if sprite_frames.get_frame_texture(&"idle", 0).get_width() > 16 else 0)
	match row["mode"]:
		"always":
			frame = int(_time * 8) % count
			if touching:
				_bite(hero, 0.9)
		"cycle":
			frame = int(phase * count) % count
			var live := phase > 0.45 and phase < 0.8
			if live and not _acted and hero.position.distance_to(position) < 90:
				Sound.play(row["sound"])
			_acted = live
			if live and touching:
				_bite(hero, period)
		"move":
			frame = int(_time * 10) % count
			position.x += _direction * 60 * delta
			if position.x < 60 or position.x > 420:
				_direction = -_direction
				position.x = clampf(position.x, 60, 420)
			if touching:
				_bite(hero, 0.9)
		"snap":
			if touching and not _bitten:
				_bitten = true
				frame = count - 1
				_bite(hero, 99.0)
		"shoot":
			frame = int(phase * count) % count
			if phase < 0.5:
				_acted = false
			elif not _acted:
				_acted = true
				shoot_at(hero)
		"plate":
			frame = count - 1 if touching else 0
			if touching and _wait <= 0:
				_wait = period
				Sound.play(row["sound"])
				# A plate sets off every shooting trap of the room.
				for trap: Node2D in run.traps:
					if trap.row["mode"] == "shoot":
						trap.shoot_at(hero)


func shoot_at(hero: Node2D) -> void:
	var sprite := "trap-dart"
	if row["id"] == "trap-turret":
		sprite = "proj-e-bolt-fly"
	elif row["id"] == "trap-book":
		sprite = "proj-e-dark-fly"
	elif run.biome["id"] == "desert":
		sprite = "trap-dart-poison"
	Sound.play(row["sound"])
	run._add_enemy_shot(sprite, position, position.direction_to(hero.position + Vector2(0, -6)), 110.0, row["damage"], row["status"])


func _bite(hero: Node2D, sound_gap: float) -> void:
	if row["damage"] > 0:
		hero.hurt(row["damage"], String(row["id"]).trim_prefix("trap-").replace("-", " ").capitalize())
	if row["id"] in ["trap-spores", "trap-poison-vent"]:
		hero.blind()
	if row["status"] == "slow":
		hero.slow()
	if _wait <= 0:
		_wait = sound_gap
		Sound.play(row["sound"])
