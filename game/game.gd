extends Node2D
## The run: five floors of two stages; rooms with fights, services and bosses.

signal finished(won: bool)
signal pause_requested
signal interact(kind: String)

const Room := preload("res://game/room.gd")
const Hero := preload("res://game/hero.gd")
const Enemy := preload("res://game/enemy.gd")
const Boss := preload("res://game/boss.gd")
const Projectile := preload("res://game/projectile.gd")
const Combat := preload("res://game/combat.gd")
const Controls := preload("res://game/controls.gd")
const FloorGen := preload("res://game/floor_gen.gd")
const Minimap := preload("res://game/minimap.gd")
const Weather := preload("res://game/weather.gd")

const FLOORS := 5
const WAVES := 2
## Sprite shown in the middle of each special room.
const FEATURES := {"chest": "chest", "merchant": "npc-merchant-idle", "smith": "npc-smith-idle",
	"alchemist": "npc-alch-idle", "oracle": "npc-oracle-idle", "captive": "npc-captive-idle",
	"mystic": "npc-orb-idle", "secret": "it-coin-gold"}
const SCREENS := {"chest": "FloorChest", "merchant": "MerchantGreet", "smith": "SmithRoom",
	"alchemist": "AlchemistRoom", "oracle": "Oracle", "captive": "Captive", "mystic": "Mystic", "secret": "Secret"}

var hero_id := "knight"
var floor_number := 1
var stage := 1
var cells: Dictionary
var at := Vector2i.ZERO
var coins := 0.0
var xp := 0
var kills := 0
## Multiplier from blessings, the smith and allies.
var damage_bonus := 1.0
var weapon_level := 0
var has_ally := false

var random := RandomNumberGenerator.new()
## Row of data/biomes.csv for the current floor.
var biome: Dictionary
var combat := Combat.new()
var _room: Room
var _world: Node2D
var _hero := Hero.new()
var _controls := Controls.new()
var _camera := Camera2D.new()
var _enemies: Array = []
var _shots: Array = []
var _enemy_shots: Array = []
var _boss: Boss
var _waves_left := 0
var _next_wave := 0.0
var _feature: Node2D
var _near := false
var _portal: Node2D
var _ally: Node2D
var _ally_cooldown := 0.0
var _layer := CanvasLayer.new()
var _info := Label.new()
var _hp := ColorRect.new()
var _boss_bar := ColorRect.new()
var _boss_name := Label.new()
var _energy := ColorRect.new()
var _weather := Weather.new()
var _floor_layer: Node2D
var _map := Minimap.new()
var _time := 0.0
var _done := false


func _ready() -> void:
	random.randomize()
	RenderingServer.set_default_clear_color(Color(0.07, 0.06, 0.11))
	combat.run = self
	_hero.setup(hero_id)
	_hero.died.connect(_on_died)
	_hero.add_child(_camera)
	_build_hud()
	_new_stage()


# --- stages and rooms ---

func _new_stage() -> void:
	if stage == 1:
		var choices: Array = Data.biomes.values().filter(func(row: Dictionary) -> bool: return int(row["tier"]) == floor_number)
		biome = choices[random.randi() % choices.size()]
		_weather.sprite = biome["weather"]
	cells = FloorGen.generate(random, stage)
	at = Vector2i.ZERO
	_enter(at, Vector2i.ZERO)


## Builds the room at a grid cell; "from" is the side the hero walks in through.
func _enter(cell: Vector2i, from: Vector2i) -> void:
	at = cell
	var info: Dictionary = cells[cell]
	info["visited"] = true
	if _world:
		_world.remove_child(_hero)
		_world.queue_free()
		_room.queue_free()
	_enemies.clear()
	_shots.clear()
	_enemy_shots.clear()
	combat.clear()
	_boss = null
	_feature = null
	_portal = null
	_ally = null
	_room = Room.new()
	_room.setup(info["doors"], hash([floor_number, stage, cell, biome["id"]]), biome, info["type"] in ["mini", "boss"])
	add_child(_room)
	# Remains and stains lie under everyone.
	_floor_layer = Node2D.new()
	_room.add_child(_floor_layer)
	_world = Node2D.new()
	_world.y_sort_enabled = true
	add_child(_world)
	_hero.position = Room.SIZE / 2 if from == Vector2i.ZERO else Room.entrance(from)
	_world.add_child(_hero)
	for item: Array in _room.decor:
		_sprite(item[0], item[1])
	_camera.reset_smoothing()
	var type: String = info["type"]
	_waves_left = WAVES if type == "fight" and not info["cleared"] else 0
	_next_wave = 0.4
	if type in ["mini", "boss"]:
		if info["cleared"]:
			_add_portal()
		else:
			_spawn_boss(type)
	if FEATURES.has(type):
		info["cleared"] = true
		_add_feature(FEATURES[type] if not (type == "chest" and info["used"]) else "chest-open")
		if info["used"] and type in ["captive", "secret"]:
			_feature.hide()
	if type == "start":
		info["cleared"] = true
	_room.set_locked(_waves_left > 0 or _boss != null)
	if has_ally:
		_ally = _sprite("npc-captive-idle", _hero.position + Vector2(-16, 0))
	_map.show_map(cells, at)


func _add_feature(sprite: String) -> void:
	_feature = _sprite(sprite, Room.SIZE / 2)
	_near = _hero.position.distance_to(_feature.position) < 30


func _add_portal() -> void:
	_portal = _sprite("portal", Room.SIZE / 2 + Vector2(0, -48))


func _sprite(id: String, position_in_room: Vector2) -> AnimatedSprite2D:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": id})
	node.position = position_in_room
	node.offset = Vector2(0, -float(SpriteLibrary.entry(id)["height"]) / 3)
	node.play(&"idle")
	_world.add_child(node)
	return node


# --- frame ---

func _physics_process(delta: float) -> void:
	if not _done:
		_time += delta
	_fit_camera()
	if _hero.step(delta, _controls.move_vector(), _enemies):
		combat.fire(_hero, _hero.strength() * damage_bonus * (1.0 + 0.15 * weapon_level) * _hero.weapon["damage"])
	combat.step(delta)
	for enemy in _enemies.duplicate():
		enemy.step(delta, _hero)
	for shot in _shots.duplicate():
		if not shot.step(delta, _enemies, _room.inner(), combat.on_hit):
			_shots.erase(shot)
			shot.queue_free()
	for shot in _enemy_shots.duplicate():
		if not shot.step_hostile(delta, _hero, _room.inner()):
			_enemy_shots.erase(shot)
			shot.queue_free()
	_remove_dead()
	if _hero.is_alive() and not _done:
		_step_room(delta)
	_update_hud()


func _step_room(delta: float) -> void:
	var info: Dictionary = cells[at]
	if _enemies.is_empty() and _waves_left > 0:
		_next_wave -= delta
		if _next_wave <= 0:
			_spawn_wave()
	elif _enemies.is_empty() and _room.locked:
		_on_cleared(info)
	if _feature:
		var distance := _hero.position.distance_to(_feature.position)
		if distance < 22 and not _near and not info["used"]:
			_near = true
			_controls.release()
			interact.emit(SCREENS[info["type"]])
			return
		_near = _near and distance < 34
	if _portal and _hero.position.distance_to(_portal.position) < 12:
		_next_stage()
		return
	if _ally:
		_step_ally(delta)
	if not _room.locked:
		for direction: Vector2i in _room.doors:
			var past := (_hero.position - Room.entrance(direction)).dot(Vector2(direction))
			if past > 13 and absf((_hero.position - Room.SIZE / 2).dot(Vector2(direction.y, direction.x))) < 18:
				_enter(at + direction, -direction)
				return


func _on_cleared(info: Dictionary) -> void:
	info["cleared"] = true
	_room.set_locked(false)
	if _hero.ability["passive"] == "grace":
		_hero.heal(_hero.max_hp * 0.08)
	for shot in _enemy_shots:
		shot.queue_free()
	_enemy_shots.clear()
	_map.show_map(cells, at)
	if info["type"] == "boss" and floor_number == FLOORS:
		_done = true
		_controls.release()
		finished.emit(true)
	elif info["type"] in ["mini", "boss"]:
		_hero.heal(_hero.max_hp * 0.25)
		_add_portal()


func _next_stage() -> void:
	_controls.release()
	if stage == 1:
		stage = 2
	else:
		stage = 1
		floor_number += 1
	_new_stage()


func _step_ally(delta: float) -> void:
	var goal := _hero.position + Vector2(-18 if _hero.aim.x > 0 else 18, 4)
	_ally.position = _ally.position.lerp(goal, minf(delta * 4, 1))
	_ally_cooldown -= delta
	if _ally_cooldown > 0:
		return
	for enemy in _enemies:
		if enemy.is_awake() and _ally.position.distance_to(enemy.position) < 150:
			_ally_cooldown = 1.0
			var shot := Projectile.new()
			shot.setup("bullet", _ally.position.direction_to(enemy.position), 220, 7.0)
			shot.position = _ally.position + Vector2(0, -8)
			add_shot(shot)
			return


func _remove_dead() -> void:
	for enemy in _enemies.duplicate():
		if enemy.hp <= 0:
			kills += 1
			_hero.energy = minf(_hero.energy + 3, _hero.max_energy)
			coins += enemy.cost * 1.5
			xp += enemy.cost * 2
			effect("fx-poof", enemy.position + Vector2(0, -enemy.radius))
			_drop_remains(enemy)
			if enemy == _boss:
				_boss = null
			_enemies.erase(enemy)
			enemy.queue_free()


# --- what combat needs from the run ---

func hero() -> Node2D:
	return _hero


func enemies() -> Array:
	return _enemies


func add_shot(shot: Node2D) -> void:
	_shots.append(shot)
	_world.add_child(shot)


## A looping picture that stays until its owner frees it.
func marker(sprite: String, where: Vector2) -> AnimatedSprite2D:
	return _sprite(sprite, where)


## A short straight flash for beams and lightning.
func flash_line(from: Vector2, to: Vector2, color: Color) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.width = 2
	line.default_color = color
	_world.add_child(line)
	line.create_tween().tween_property(line, "modulate:a", 0.0, 0.12).finished.connect(line.queue_free)


func use_ability() -> void:
	if not _done and _hero.cast():
		combat.ability(_hero, _hero.strength() * damage_bonus)


func _add_enemy_shot(sprite: String, from: Vector2, direction: Vector2, speed: float, damage: float, status: String) -> void:
	var shot := Projectile.new()
	shot.setup(sprite, direction, speed, damage)
	shot.position = from
	shot.life = 6.0
	shot.status = status
	_enemy_shots.append(shot)
	_world.add_child(shot)


func _add_enemy(enemy: CharacterBody2D) -> void:
	enemy.shoot.connect(_add_enemy_shot)
	enemy.summon.connect(_summon)
	_enemies.append(enemy)
	_world.add_child(enemy)


func _on_roar(boss: Node2D) -> void:
	effect("boss-fx-roar", boss.position + Vector2(0, -boss.radius * 2))
	effect("boss-fx-embers", boss.position + Vector2(0, -boss.radius))
	var aura := AnimatedSprite2D.new()
	aura.sprite_frames = SpriteLibrary.animations({"idle": "boss-fx-aura"})
	aura.show_behind_parent = true
	boss.add_child(aura)
	aura.play(&"idle")


## Leaves the body (or the boss's death animation) on the floor.
func _drop_remains(enemy: Node2D) -> void:
	if enemy.is_boss:
		var row: Dictionary = enemy._boss
		if row["death"] != "":
			effect(row["death"], enemy.position + Vector2(0, -enemy.radius))
		for offset in [-14.0, 14.0]:
			_lay("dec-deb-stone", enemy.position + Vector2(offset, 4))
	else:
		_lay(enemy.remains, enemy.position)
		if enemy.status.active.has("freeze"):
			_lay("dec-st-frost", enemy.position)
		elif enemy.status.active.has("burn"):
			_lay("dec-st-scorch", enemy.position)


## A still picture on the floor: the last frame of the sprite.
func _lay(sprite: String, where: Vector2) -> void:
	if sprite == "":
		return
	var picture := Sprite2D.new()
	picture.texture = SpriteLibrary.frame(sprite, int(SpriteLibrary.entry(sprite)["frames"]) - 1)
	picture.position = where
	_floor_layer.add_child(picture)


## Summoned helpers are capped so a slow fight cannot snowball.
func _summon(id: String, where: Vector2) -> void:
	if _enemies.size() >= 8:
		return
	var row: Dictionary = Data.floors[str(floor_number)]
	var enemy := Enemy.new()
	enemy.setup(id, row["hp"], row["dmg"])
	enemy.position = where.clamp(_room.inner().position + Vector2(8, 8), _room.inner().end - Vector2(8, 8))
	_add_enemy(enemy)


## Each wave spends half of the floor's budget on random enemies.
func _spawn_wave() -> void:
	_waves_left -= 1
	_next_wave = 0.8
	var row: Dictionary = Data.floors[str(floor_number)]
	var budget := int(row["budget"]) / WAVES
	var area := _room.inner().grow(-12)
	while budget > 0:
		# Only enemies of this floor that the rest of the budget can pay for.
		var pool: Array = Data.enemies.keys().filter(func(id: String) -> bool:
			return Data.enemies[id]["biome"] == biome["id"] and Data.enemies[id]["cost"] <= budget)
		if pool.is_empty():
			break
		var enemy := Enemy.new()
		enemy.setup(pool[random.randi() % pool.size()], row["hp"], row["dmg"])
		budget -= enemy.cost
		enemy.position = _free_point(area)
		_add_enemy(enemy)


func _free_point(area: Rect2) -> Vector2:
	var point := Vector2.ZERO
	for attempt in 20:
		point = area.position + Vector2(random.randf(), random.randf()) * area.size
		if point.distance_to(_hero.position) >= 80:
			break
	return point


func _spawn_boss(type: String) -> void:
	var row: Dictionary = Data.floors[str(floor_number)]
	_boss = Boss.new()
	var kind := "mini" if type == "mini" else "boss"
	var choices: Array = Data.bosses.keys().filter(func(id: String) -> bool:
		return Data.bosses[id]["biome"] == biome["id"] and Data.bosses[id]["kind"] == kind)
	_boss.setup_boss(choices[random.randi() % choices.size()], row["boss_hp" if type == "boss" else "miniboss_hp"], row["dmg"])
	_boss.roared.connect(_on_roar)
	_boss.position = Room.SIZE / 2 + Vector2(0, -40)
	if _boss.position.distance_to(_hero.position) < 90:
		_boss.position = Room.SIZE - _hero.position
	_add_enemy(_boss)


func effect(sprite: String, where: Vector2) -> AnimatedSprite2D:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": sprite}, ["idle"])
	node.position = where
	node.animation_finished.connect(node.queue_free)
	_world.add_child(node)
	node.play(&"idle")
	return node


# --- HUD ---

func _build_hud() -> void:
	add_child(_layer)
	_layer.add_child(_weather)
	_bar(_hp, Vector2(12, 10), Color(0.9, 0.25, 0.35))
	_bar(_energy, Vector2(12, 19), Color(0.3, 0.8, 0.95))
	_info.position = Vector2(11, 27)
	_info.add_theme_font_size_override("font_size", 9)
	_layer.add_child(_info)
	_bar(_boss_bar, Vector2.ZERO, Color(0.95, 0.6, 0.2))
	_boss_name.add_theme_font_size_override("font_size", 9)
	_layer.add_child(_boss_name)
	_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map.position = Vector2(-48, 62)
	_layer.add_child(_map)
	_controls.dodge_pressed.connect(func() -> void:
		_hero.dodge(_controls.move_vector())
		effect("dec-fx-dash", _hero.position))
	_controls.ability_pressed.connect(use_ability)
	_layer.add_child(_controls)
	var pause := Button.new()
	pause.text = "II"
	pause.focus_mode = Control.FOCUS_NONE
	pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause.position = Vector2(-34, 6)
	pause.size = Vector2(28, 22)
	pause.pressed.connect(func() -> void: pause_requested.emit())
	_layer.add_child(pause)


func _bar(bar: ColorRect, where: Vector2, color: Color) -> void:
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.6)
	back.position = Vector2(-1, -1)
	back.size = Vector2(112, 8)
	back.show_behind_parent = true
	bar.color = color
	bar.position = where
	bar.size = Vector2(110, 6)
	bar.add_child(back)
	_layer.add_child(bar)


func _update_hud() -> void:
	_hp.size.x = 110 * _hero.hp / _hero.max_hp
	_energy.size.x = 110 * _hero.energy / _hero.max_energy
	_controls.set_ability(_hero.ability["name"], _hero.ability_wait, _hero.energy >= _hero.ability["cost"])
	_info.text = "%s %d-%d   Coins %d" % [biome["name"], floor_number, stage, int(coins)]
	_boss_bar.visible = _boss != null
	_boss_name.visible = _boss != null
	if _boss:
		var width := get_viewport_rect().size.x
		_boss_bar.position = Vector2(width / 2 - 55, 12)
		_boss_bar.size.x = 110 * maxf(_boss.hp, 0) / _boss.max_hp
		_boss_name.position = Vector2(width / 2 - 30, 20)
		_boss_name.text = _boss.title


## Centres the room on screens wider than it.
func _fit_camera() -> void:
	var view := get_viewport_rect().size
	var spare := Vector2(maxf(view.x - Room.SIZE.x, 0), maxf(view.y - Room.SIZE.y, 0)) / 2
	_camera.limit_left = int(-spare.x)
	_camera.limit_top = int(-spare.y)
	_camera.limit_right = int(Room.SIZE.x + spare.x)
	_camera.limit_bottom = int(Room.SIZE.y + spare.y)


# --- outside control ---

## Freezes the run while a menu screen is on top of it.
func set_active(active: bool) -> void:
	_controls.release()
	_layer.visible = active
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func stats() -> Dictionary:
	return {"floor": "%d-%d" % [floor_number, stage], "depth": floor_number * 10 + stage, "kills": kills,
		"run_coins": int(coins), "xp": xp, "time": "%02d:%02d" % [int(_time) / 60, int(_time) % 60]}


func revive() -> void:
	_done = false
	_hero.revive()


## Marks the special room of this cell as spent.
func use_feature() -> void:
	cells[at]["used"] = true
	if cells[at]["type"] == "chest" and _feature:
		var position_in_room := _feature.position
		_feature.queue_free()
		_feature = _sprite("chest-open", position_in_room)


func skip_stage() -> void:
	if floor_number == FLOORS and stage == 2:
		_done = true
		finished.emit(true)
	else:
		_next_stage()


func _on_died() -> void:
	_done = true
	_controls.release()
	# Lets the death animation play before the screen changes.
	await get_tree().create_timer(1.0, false).timeout
	finished.emit(false)
