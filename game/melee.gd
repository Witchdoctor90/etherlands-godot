extends RefCounted
## Blades: each class wounds an area of its own shape, the fast ones end a combo with a
## finisher, and the rare ones throw something with every hit.

const Reactions := preload("res://game/reactions.gd")
const Projectile := preload("res://game/projectile.gd")
const Altar := preload("res://game/altar.gd")
const Shapes := preload("res://game/shapes.gd")
const Swing := preload("res://game/swing.gd")

const FINISH := 1.6
## Too near for a lash or for the head of a hammer the handle still strikes, for a part of the damage,
## so that a foe that clings to the hero in a corner is never out of harm.
const HANDLE := 0.5
const DASH := 1.4
const DASH_REACH := 1.25
## Enemy shots one swing can cut down, before the altar adds its ranks.
const CUTS := 1
## After turning shots aside the blade needs this long before it can again.
const GUARD_COOL := 0.9
const WIDE_REACH := 1.25
const WIDE_ANGLE := 1.35
## A grappling hook pulls its owner in no more often than this.
const HOOK_REST := 2.0
## How near a foe has to be for a dagger to leap behind it.
const LEAP_REACH := 80.0
const RIFT_SPIKES := 6
const SKY_SWORDS := 4

## The chains of flying hooks: [hook, line].
var _chains: Array = []
var _link: Texture2D
## Shots the swing in the making may still cut.
var cuts := 0
var _guard_wait := 0.0
var _reel_wait := 0.0


func clear() -> void:
	_reel_wait = 0.0
	_guard_wait = 0.0
	for chain: Array in _chains:
		if is_instance_valid(chain[1]):
			chain[1].queue_free()
	_chains.clear()


func attack(combat: RefCounted, hero: Node2D, damage: float) -> void:
	cuts = 0 if _guard_wait > 0 else CUTS + int(Altar.total("guard")) + (2 if combat.run.boons.has("parry") else 0)
	var finisher: bool = not hero.dash_strike and hero.weapon["combo"] and hero.combo == 2
	if hero.dash_strike:
		_dash(combat, hero, damage)
	elif finisher:
		_finish(combat, hero, damage * (1.5 if combat.run.boons.has("finisher") else 1.0))
	else:
		_swing(combat, hero, damage)
	if hero.weapon["slash"] != "" and hero.pay_slash():
		_project(combat, hero, damage * hero.weapon["slash_share"], finisher)


func _swing(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var shape := _shape(combat, hero)
	_strike_area(combat, hero, shape, hero.aim, damage, hero.weapon["knock"])
	_draw_area(combat, hero, shape, hero.aim, hero.combo == 1)
	if hero.weapon["template"] == "hammer":
		Sound.play("rockfall")
		combat.run.feel.shake(0.12, 2.0)


func _dash(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var shape := _shape(combat, hero, DASH_REACH)
	_strike_area(combat, hero, shape, hero.aim, damage * DASH, maxf(hero.weapon["knock"], 6.0))
	_draw_area(combat, hero, shape, hero.aim)
	var reach: float = shape["reach"]
	var trail := _picture(combat, "fx-dash-strike", hero.position + hero.aim * reach / 2 + Vector2(0, -6), hero.weapon["element"], reach / 40.0)
	trail.rotation = hero.aim.angle()


## Only the fast classes chain a combo: blades spin, daggers leap behind, fists uppercut.
func _finish(combat: RefCounted, hero: Node2D, damage: float) -> void:
	var run: Node = combat.run
	var weapon: Dictionary = hero.weapon
	var element: String = weapon["element"]
	var aim: Vector2 = hero.aim
	var chest: Vector2 = hero.position + Vector2(0, -6)
	run.feel.kick(aim, 3.0)
	match weapon["template"]:
		"dagger":
			var foe: Node2D = hero.target
			if is_instance_valid(foe) and foe.is_awake() and hero.position.distance_to(foe.position) <= LEAP_REACH:
				var behind: Vector2 = foe.position + hero.position.direction_to(foe.position) * (foe.radius + 10.0)
				if not run._room.blocked(behind):
					run.effect("fx-poof", chest)
					hero.leap(behind - hero.position, 0.3)
				_land(combat, hero, foe, damage, hero.position.direction_to(foe.position), weapon["knock"], true)
				_picture(combat, "fx-combo-backstab", foe.position + Vector2(0, -foe.chest), element, 1.0)
			else:
				var stab := _shape(combat, hero, 1.2)
				_strike_area(combat, hero, stab, aim, damage * FINISH, weapon["knock"])
				_draw_area(combat, hero, stab, aim)
		"gauntlet":
			var punch := _shape(combat, hero, 1.3)
			for enemy: Node2D in _strike_area(combat, hero, punch, aim, damage * FINISH, 8.0):
				if enemy.hp > 0:
					enemy.afflict("stun")
			_draw_area(combat, hero, punch, aim)
			_picture(combat, "fx-combo-uppercut", chest + aim * punch["reach"] * 0.6 + Vector2(0, -8), element, 1.2)
		_:
			Sound.play("sword")
			var spin := Shapes.sector(_shape(combat, hero)["reach"], PI)
			_strike_area(combat, hero, spin, aim, damage * FINISH, weapon["knock"])
			_draw_area(combat, hero, spin, aim)


## The weapon's own area, as the powers of the run stretch it.
func _shape(combat: RefCounted, hero: Node2D, grow := 1.0) -> Dictionary:
	var wide: bool = combat.run.boons.has("widearc")
	return Shapes.of(hero.weapon, grow * (WIDE_REACH if wide else 1.0), WIDE_ANGLE if wide else 1.0)


func _draw_area(combat: RefCounted, hero: Node2D, shape: Dictionary, aim: Vector2, back := false) -> void:
	var swing := Swing.new()
	swing.position = hero.position + Vector2(0, -6)
	swing.setup(shape, aim, Reactions.ELEMENT_COLORS.get(hero.weapon["element"], Color("cfe8ff")), back)
	combat.run._world.add_child(swing)


## Cuts enemy shots as long as the swing has any cuts left.
func cut(run: Node, at: Vector2, aim: Vector2, reach: float, half: float) -> void:
	if cuts > 0:
		var turned: int = run.parry(at, aim, reach, half, cuts)
		cuts -= turned
		if turned > 0:
			_guard_wait = GUARD_COOL


## Everyone inside the area takes the hit; returns them. It is measured chest to body,
## which is where the area is drawn.
func _strike_area(combat: RefCounted, hero: Node2D, shape: Dictionary, aim: Vector2, damage: float, knock: float) -> Array:
	var struck: Array = []
	var chest: Vector2 = hero.position + Vector2(0, -6)
	var around: bool = shape["shape"] == "sector" and shape["half"] >= PI
	for enemy: Node2D in combat.run.enemies():
		var offset: Vector2 = enemy.position + Vector2(0, -enemy.chest) - chest
		if enemy.is_awake() and Shapes.hits(shape, aim, offset, enemy.girth):
			# All around, everyone is thrown outwards.
			_land(combat, hero, enemy, damage, offset.normalized() if around else aim, knock)
			struck.append(enemy)
		elif enemy.is_awake() and Shapes.inside(shape, aim, offset, enemy.girth):
			_land(combat, hero, enemy, damage * HANDLE, aim, knock)
			struck.append(enemy)
	_guard(combat, hero, aim, shape["reach"], Shapes.spread(shape), damage)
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


func _project(combat: RefCounted, hero: Node2D, damage: float, finisher := false) -> void:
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
			for i in SKY_SWORDS if finisher else SKY_SWORDS / 2:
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
		_link = SpriteLibrary.loose("proj-chain-link")
	var line := Line2D.new()
	line.texture = _link
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	line.width = 8
	run._world.add_child(line)
	_chains.append([hook, line])


## The hook has caught: the hero flies to the foe, not the foe to the hero.
func reel(run: Node, enemy: Node2D) -> void:
	if _reel_wait > 0:
		return
	_reel_wait = HOOK_REST
	var hero: Node2D = run.hero()
	var way: Vector2 = hero.position.direction_to(enemy.position)
	var far: float = hero.position.distance_to(enemy.position) - enemy.radius - 14.0
	if far > 0:
		run.effect("fx-dust", hero.position)
		hero.leap(way * far, 0.3)
		Sound.play("roll")


## Draws each chain from the hero to its hook for as long as it flies.
func step(delta: float) -> void:
	_guard_wait -= delta
	_reel_wait -= delta
	for chain: Array in _chains.duplicate():
		var hook: Variant = chain[0]
		if not is_instance_valid(hook) or hook.is_queued_for_deletion():
			chain[1].queue_free()
			_chains.erase(chain)
			continue
		var owner_of: Node2D = hook.get_meta("hook")
		chain[1].points = PackedVector2Array([owner_of.position + Vector2(0, -6), hook.position])
