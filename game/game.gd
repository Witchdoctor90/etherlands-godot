extends Node2D
## The run: one room, auto-aim shooting, waves of enemies (floors come in stage 2).

signal finished(won: bool)
signal pause_requested

const Room := preload("res://game/room.gd")
const Hero := preload("res://game/hero.gd")
const Enemy := preload("res://game/enemy.gd")
const Projectile := preload("res://game/projectile.gd")
const Controls := preload("res://game/controls.gd")

const WAVES := 3

var hero_id := "knight"

var _room := Room.new()
var _world := Node2D.new()
var _hero := Hero.new()
var _controls := Controls.new()
var _camera := Camera2D.new()
var _enemies: Array = []
var _shots: Array = []
var _wave := 0
var _kills := 0
var _next_wave := 0.8
var _info := Label.new()
var _hp := ColorRect.new()
var _layer := CanvasLayer.new()
var _time := 0.0
var _coins := 0.0
var _done := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.07, 0.06, 0.11))
	add_child(_room)
	_world.y_sort_enabled = true
	add_child(_world)
	_hero.setup(hero_id)
	_hero.position = Vector2(_room.pixel_size()) / 2
	_hero.died.connect(_on_died)
	_world.add_child(_hero)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = _room.pixel_size().x
	_camera.limit_bottom = _room.pixel_size().y
	_hero.add_child(_camera)
	_build_hud()


func _build_hud() -> void:
	var layer := _layer
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.6)
	back.position = Vector2(11, 9)
	back.size = Vector2(112, 8)
	layer.add_child(back)
	_hp.color = Color(0.9, 0.25, 0.35)
	_hp.position = Vector2(12, 10)
	_hp.size = Vector2(110, 6)
	layer.add_child(_hp)
	_info.position = Vector2(11, 18)
	_info.add_theme_font_size_override("font_size", 9)
	layer.add_child(_info)
	_controls.dodge_pressed.connect(func() -> void: _hero.dodge(_controls.move_vector()))
	layer.add_child(_controls)
	var pause := Button.new()
	pause.text = "II"
	pause.focus_mode = Control.FOCUS_NONE
	pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause.position = Vector2(-34, 6)
	pause.size = Vector2(28, 22)
	pause.pressed.connect(func() -> void: pause_requested.emit())
	layer.add_child(pause)


## Freezes the run while a menu screen is on top of it.
func set_active(active: bool) -> void:
	_controls.release()
	_layer.visible = active
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func stats() -> Dictionary:
	return {"wave": _wave, "kills": _kills, "run_coins": int(_coins), "time": "%02d:%02d" % [int(_time) / 60, int(_time) % 60]}


func revive() -> void:
	_done = false
	_hero.revive()


func _physics_process(delta: float) -> void:
	if not _done:
		_time += delta
	if _hero.step(delta, _controls.move_vector(), _enemies):
		_shoot()
	for enemy in _enemies:
		enemy.step(delta, _hero)
	for shot in _shots.duplicate():
		if not shot.step(delta, _enemies, _room.inner()):
			_shots.erase(shot)
			shot.queue_free()
	for enemy in _enemies.duplicate():
		if enemy.hp <= 0:
			_kills += 1
			_coins += enemy.cost * 1.5
			_effect("fx-poof", enemy.position + Vector2(0, -5))
			_enemies.erase(enemy)
			enemy.queue_free()
	if _enemies.is_empty() and _hero.is_alive() and not _done:
		_next_wave -= delta
		if _next_wave <= 0:
			if _wave >= WAVES:
				_done = true
				_controls.release()
				finished.emit(true)
			else:
				_spawn_wave()
	_hp.size.x = 110 * _hero.hp / _hero.max_hp
	_info.text = "Wave %d   Kills %d" % [_wave, _kills]


func _shoot() -> void:
	var weapon: Dictionary = _hero.weapon
	var pellets := int(weapon["pellets"])
	for i in pellets:
		var angle := 0.0
		if pellets > 1:
			angle = deg_to_rad(weapon["spread"]) * (float(i) / (pellets - 1) - 0.5)
		else:
			angle = deg_to_rad(randf_range(-0.5, 0.5) * weapon["spread"])
		var shot := Projectile.new()
		shot.setup(weapon["projectile"], _hero.aim.rotated(angle), weapon["speed"], weapon["damage"])
		shot.position = _hero.position + Vector2(0, -6) + _hero.aim * 12
		_shots.append(shot)
		_world.add_child(shot)


## Each wave has a fixed budget of points, spent on random enemies.
func _spawn_wave() -> void:
	_wave += 1
	_next_wave = 1.0
	var budget := 8 + 4 * _wave
	var area := _room.inner().grow(-12)
	while budget > 0:
		var id: String = Data.enemies.keys().pick_random()
		var enemy := Enemy.new()
		enemy.setup(id)
		budget -= enemy.cost
		enemy.position = area.position + Vector2(randf(), randf()) * area.size
		while enemy.position.distance_to(_hero.position) < 80:
			enemy.position = area.position + Vector2(randf(), randf()) * area.size
		_enemies.append(enemy)
		_world.add_child(enemy)


func _effect(sprite: String, at: Vector2) -> void:
	var effect := AnimatedSprite2D.new()
	effect.sprite_frames = SpriteLibrary.animations({"idle": sprite}, ["idle"])
	effect.position = at
	effect.animation_finished.connect(effect.queue_free)
	_world.add_child(effect)
	effect.play(&"idle")


func _on_died() -> void:
	_done = true
	_controls.release()
	# Lets the death animation play before the screen changes.
	await get_tree().create_timer(1.0, false).timeout
	finished.emit(false)
