extends RefCounted
## Blades: two plain swings, a finisher of their own class, and what the rare ones throw with it.

const Reactions := preload("res://game/reactions.gd")
const Projectile := preload("res://game/projectile.gd")
const Altar := preload("res://game/altar.gd")

const FINISH := 1.6
const DASH := 1.4
const DASH_REACH := 1.25
const LUNGE_STEP := 16.0
const LUNGE_TIME := 0.14
## Enemy shots one swing can cut down, before the altar adds its ranks.
const CUTS := 2
const WIDE_REACH := 1.25
const WIDE_ANGLE := 1.35
const LUNGE_WIDTH := 12.0
const SLAM_RADIUS := 42.0
## How near a foe has to be for a dagger to leap behind it.
const LEAP_REACH := 80.0
const RIFT_SPIKES := 6
const SKY_SWORDS := 4

## The chains of flying hooks: [hook, line].
var _chains: Array = []
var _link: Texture2D
## Shots the swing in the making may still cut.
var cuts := 0


func clear() -> void:
	for chain: Array in _chains:
		if is_instance_valid(chain[1]):
			chain[1].queue_free()
	_chains.clear()


func attack(combat: RefCounted, hero: Node2D, damage: float) -> void:
	cuts = CUTS + int(Altar.total("guard")) + (2 if combat.run.boons.has("parry") else 0)
	if hero.dash_strike:
		_dash(combat, hero, damage)
	elif hero.combo < 2:
		_swing(combat, hero, damage)
	else:
		_finish(combat, hero, damage * (1.5 if combat.run.boons.has("finisher") else 1.0))
		if hero.weapon["slash"] != "" and hero.pay_slash():
			_project(combat, hero, damage)


func _swing(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var weapon: Dictionary = hero.weapon
	var half := deg_to_rad(weapon["spread"]) / 2
	_arc(combat, hero, hero.aim, weapon["reach"], half, damage, weapon["knock"])
	var picture: String = weapon["projectile"]
	if picture == "fx-slash":
		picture = {"fire": "fx-slash-fire", "ice": "fx-slash-ice", "shadow": "fx-slash-shadow", "poison": "fx-slash-shadow",
			"arcane": "fx-slash-arcane"}.get(weapon["element"], picture)
	var slash: AnimatedSprite2D = combat.run.effect(picture, hero.position + hero.aim * weapon["reach"] * 0.6 + Vector2(0, -6))
	slash.rotation = hero.aim.angle()
	slash.scale = Vector2.ONE * clampf(weapon["reach"] / 42.0, 1.0, 1.6) * (WIDE_REACH if combat.run.boons.has("widearc") else 1.0)
	# The second hit comes back the other way.
	slash.flip_v = hero.combo == 1


func _dash(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var reach: float = hero.weapon["reach"] * DASH_REACH
	_arc(combat, hero, hero.aim, reach, maxf(deg_to_rad(hero.weapon["spread"]) / 2, PI / 4), damage * DASH, maxf(hero.weapon["knock"], 6.0))
	var trail := _picture(combat, "fx-dash-strike", hero.position + hero.aim * reach / 2 + Vector2(0, -6), hero.weapon["element"], reach / 40.0)
	trail.rotation = hero.aim.angle()


func _finish(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var run: Node = combat.run
	var weapon: Dictionary = hero.weapon
	var element: String = weapon["element"]
	var reach: float = weapon["reach"]
	var aim: Vector2 = hero.aim
	var chest: Vector2 = hero.position + Vector2(0, -6)
	run.feel.kick(aim, 3.0)
	match weapon["template"]:
		"spear":
			hero.glide(aim * LUNGE_STEP, LUNGE_TIME)
			var from: Vector2 = hero.position
			var to: Vector2 = from + aim * (reach * 1.3 + LUNGE_STEP * 0.5)
			for enemy: Node2D in run.enemies():
				if enemy.is_awake() and Geometry2D.get_closest_point_to_segment(enemy.position, from, to).distance_to(enemy.position) <= LUNGE_WIDTH + enemy.radius:
					_land(combat, hero, enemy, damage * FINISH, aim, weapon["knock"])
			_guard(combat, hero, aim, reach * 1.3, PI / 8, damage)
			var trail := _picture(combat, "fx-combo-lunge", from + aim * reach * 0.65 + Vector2(0, -6), element, reach * 1.3 / 64.0)
			trail.rotation = aim.angle()
		"hammer":
			var at: Vector2 = hero.position + aim * reach * 0.7
			Sound.play("rockfall")
			run.feel.shake(0.18, 3.0)
			for enemy: Node2D in run.enemies():
				if enemy.is_awake() and at.distance_to(enemy.position) <= SLAM_RADIUS + enemy.radius:
					_land(combat, hero, enemy, damage * FINISH, at.direction_to(enemy.position), maxf(weapon["knock"], Reactions.HEAVY_KNOCK))
			run.loot.swing(hero.position, aim, reach, PI / 2)
			run.cover.hit_area(at, SLAM_RADIUS, damage)
			cut(run, at, aim, SLAM_RADIUS, PI)
			_picture(combat, "fx-combo-slam", at + Vector2(0, -6), element, SLAM_RADIUS * 2 / 48.0)
		"whip":
			var wide := reach * 0.85
			_arc(combat, hero, aim, wide, PI, damage * FINISH, 9.0)
			_picture(combat, "fx-ring-wave", chest, element, wide * 2 / 96.0)
		"dagger":
			var foe: Node2D = hero.target
			if is_instance_valid(foe) and foe.is_awake() and hero.position.distance_to(foe.position) <= LEAP_REACH:
				var behind: Vector2 = foe.position + hero.position.direction_to(foe.position) * (foe.radius + 10.0)
				if not run._room.blocked(behind):
					run.effect("fx-poof", chest)
					hero.leap(behind - hero.position, 0.3)
				_land(combat, hero, foe, damage, hero.position.direction_to(foe.position), weapon["knock"], true)
				_picture(combat, "fx-combo-backstab", foe.position + Vector2(0, -foe.radius), element, 1.0)
			else:
				_arc(combat, hero, aim, reach, deg_to_rad(weapon["spread"]) / 2, damage * FINISH, weapon["knock"])
				_picture(combat, "fx-combo-backstab", chest + aim * reach * 0.7, element, 1.0)
		"gauntlet":
			var half := deg_to_rad(weapon["spread"]) / 2
			for enemy: Node2D in _arc(combat, hero, aim, reach, half, damage * FINISH, 8.0):
				if enemy.hp > 0:
					enemy.afflict("stun")
			_picture(combat, "fx-combo-uppercut", chest + aim * reach * 0.6 + Vector2(0, -8), element, 1.2)
		_:
			Sound.play("sword")
			_arc(combat, hero, aim, reach, PI, damage * FINISH, weapon["knock"])
			_picture(combat, "fx-combo-spin", chest, element, reach * 2 / 48.0)


## Cuts enemy shots as long as the swing has any cuts left.
func cut(run: Node, at: Vector2, aim: Vector2, reach: float, half: float) -> void:
	if cuts > 0:
		cuts -= run.parry(at, aim, reach, half, cuts)


## Everyone in a slice before the hero takes the hit; returns them.
func _arc(combat: RefCounted, hero: Node2D, aim: Vector2, reach: float, half: float, damage: float, knock: float) -> Array:
	var struck: Array = []
	if combat.run.boons.has("widearc"):
		reach *= WIDE_REACH
		half = minf(half * WIDE_ANGLE, PI)
	for enemy: Node2D in combat.run.enemies():
		var offset: Vector2 = enemy.position - hero.position
		if enemy.is_awake() and offset.length() <= reach + enemy.radius and (half >= PI or absf(aim.angle_to(offset)) <= half):
			# All around, everyone is thrown outwards.
			_land(combat, hero, enemy, damage, offset.normalized() if half >= PI else aim, knock)
			struck.append(enemy)
	_guard(combat, hero, aim, reach, half, damage)
	return struck


## The blade also cuts enemy shots, a little wider than it wounds, and breaks what stands there.
func _guard(combat: RefCounted, hero: Node2D, aim: Vector2, reach: float, half: float, damage: float) -> void:
	combat._parry = [hero, aim, reach + 8.0, maxf(half, PI / 3)]
	combat._parry_left = combat.PARRY_TIME
	cut(combat.run, hero.position, aim, combat._parry[2], combat._parry[3])
	combat.run.loot.swing(hero.position, aim, reach, half)
	combat.run.cover.swing(hero.position, aim, reach, half, damage)


func _land(combat: RefCounted, hero: Node2D, enemy: Node2D, damage: float, way: Vector2, knock: float, sure := false) -> void:
	var weapon: Dictionary = hero.weapon
	combat.strike(enemy, damage, way * Reactions.force(knock), weapon["status"], weapon["chance"] * weapon["proc"], weapon["element"], sure)
	combat._splash(enemy, weapon["element"], damage)
	combat._hit_effect(enemy, weapon["element"])


## A grey effect of the pack, sized and painted in the weapon's element.
func _picture(combat: RefCounted, sprite: String, at: Vector2, element: String, size: float) -> AnimatedSprite2D:
	var node: AnimatedSprite2D = combat.run.effect(sprite, at)
	node.scale = Vector2.ONE * size
	Reactions.paint(node, sprite, element)
	return node


func _project(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var run: Node = combat.run
	var weapon: Dictionary = hero.weapon
	var element: String = weapon["element"]
	var aim: Vector2 = hero.aim
	match weapon["slash"]:
		"wave":
			_shot(combat, hero, "proj-blade-wave-fly", aim, damage, 240, 0.7, 99)
		"twin":
			for turn: float in [-0.06, 0.06]:
				_shot(combat, hero, "proj-blade-wave-fly", aim.rotated(turn), damage * 0.7, 240, 0.7, 99)
		"ghost":
			for turn: float in [-0.3, 0.0, 0.3]:
				_shot(combat, hero, "proj-sword-fly", aim.rotated(turn), damage * 0.5, 250, 0.7, 1)
		"lance":
			_shot(combat, hero, "proj-b-lance-fly", aim, damage, 420, 0.5, 99)
		"reaper":
			var scythe := _shot(combat, hero, "proj-reaper-fly", aim, damage * 0.8, 220, 1.6, 99)
			scythe.back_to = hero
		"fist":
			_shot(combat, hero, "proj-fist-fly", aim, damage, 260, 0.8, 0).force = Reactions.force(9)
		"hook":
			var hook := _shot(combat, hero, "proj-hook", aim, damage, 380, 0.4, 0)
			hook.set_meta("hook", hero)
			_chain(run, hook)
		"sky":
			var at: Vector2 = hero.target.position if hero.target else hero.position + aim * 80
			var hit := _hit(weapon, damage * 0.45)
			for i in SKY_SWORDS:
				var point: Vector2 = at + Vector2.from_angle(i * 2.4) * 16.0 * sqrt(float(i))
				combat.casts._after(0.12 + 0.09 * i, func() -> void:
					var sword: AnimatedSprite2D = run.marker("proj-sword-fly", point + Vector2(0, -70))
					sword.offset = Vector2.ZERO
					sword.rotation = PI / 2
					Reactions.paint(sword, "proj-sword-fly", element)
					combat.casts._marks.append(sword)
					var fall := sword.create_tween()
					fall.tween_property(sword, "position", point, 0.18)
					fall.tween_callback(sword.queue_free))
				combat.casts._after(0.3 + 0.09 * i, func() -> void:
					run.effect("fx-hit", point + Vector2(0, -6))
					combat.casts._area(combat, point, 18.0, hit, false))
		"rift":
			var hit := _hit(weapon, damage)
			var start: Vector2 = hero.position
			for i in RIFT_SPIKES:
				var point: Vector2 = start + aim * (30.0 + i * 20.0)
				if run._room.blocked(point):
					break
				combat.casts._after(0.05 * i, func() -> void:
					Reactions.paint(run.effect("fx-spikes", point + Vector2(0, -12)), "fx-spikes", element)
					combat.casts._area(combat, point, 14.0, hit, false))
		"claws":
			var from: Vector2 = hero.position
			var to: Vector2 = from + aim * 96.0
			for enemy: Node2D in run.enemies():
				if enemy.is_awake() and Geometry2D.get_closest_point_to_segment(enemy.position, from, to).distance_to(enemy.position) <= 12.0 + enemy.radius:
					_land(combat, hero, enemy, damage, aim, weapon["knock"])
			cut(run, from, aim, 96.0, PI / 6)
			for i in 3:
				var rake := _picture(combat, "fx-claws", from + Vector2(0, -6) + aim * (30.0 + i * 28.0), element, 1.0 + i * 0.15)
				rake.rotation = aim.angle()
		"chain":
			Sound.play("sword")
			var hit := _hit(weapon, damage)
			combat.casts._after(0.18, func() -> void:
				if not is_instance_valid(hero):
					return
				var chest: Vector2 = hero.position + Vector2(0, -6)
				_picture(combat, "fx-combo-spin", chest, element, 4.2)
				_picture(combat, "fx-ring-wave", chest, element, 2.1)
				combat.casts._area(combat, hero.position, 100.0, hit, false)
				cut(run, hero.position, hero.aim, 100.0, PI))


func _hit(weapon: Dictionary, damage: float) -> Dictionary:
	return {"damage": damage, "status": weapon["status"], "chance": weapon["chance"] * weapon["proc"], "element": weapon["element"],
		"force": Reactions.force(weapon["knock"])}


func _shot(combat: RefCounted, hero: Node2D, sprite: String, way: Vector2, damage: float, speed: float, life: float, pierce: int) -> AnimatedSprite2D:
	var weapon: Dictionary = hero.weapon
	var shot := Projectile.new()
	shot.setup(sprite, way, speed, damage)
	shot.position = hero.position + Vector2(0, -6) + way * 10
	shot.life = life
	shot.pierce = pierce
	shot.status = weapon["status"]
	shot.chance = weapon["chance"]
	shot.proc = weapon["proc"]
	shot.element = weapon["element"]
	shot.force = Reactions.force(weapon["knock"])
	Reactions.paint(shot, sprite, weapon["element"])
	combat.run.add_shot(shot)
	return shot


func _chain(run: Node, hook: Node2D) -> void:
	if not _link:
		_link = ImageTexture.create_from_image(SpriteLibrary.frame("proj-chain-link").get_image())
	var line := Line2D.new()
	line.texture = _link
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	line.width = 8
	run._world.add_child(line)
	_chains.append([hook, line])


## The hook has caught: the hero flies to the foe, not the foe to the hero.
func reel(run: Node, enemy: Node2D) -> void:
	var hero: Node2D = run.hero()
	var way: Vector2 = hero.position.direction_to(enemy.position)
	var far: float = hero.position.distance_to(enemy.position) - enemy.radius - 14.0
	if far > 0:
		run.effect("fx-dust", hero.position)
		hero.leap(way * far, 0.3)
		Sound.play("roll")


## Draws each chain from the hero to its hook for as long as it flies.
func step() -> void:
	for chain: Array in _chains.duplicate():
		var hook: Variant = chain[0]
		if not is_instance_valid(hook) or hook.is_queued_for_deletion():
			chain[1].queue_free()
			_chains.erase(chain)
			continue
		var owner_of: Node2D = hook.get_meta("hook")
		chain[1].points = PackedVector2Array([owner_of.position + Vector2(0, -6), hook.position])
