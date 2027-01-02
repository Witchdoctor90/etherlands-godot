extends RefCounted
## How weapons and abilities turn into hits. Every attack pattern is a "kind" in data/templates.csv.

const Skins := preload("res://game/skins.gd")
const OutfitFx := preload("res://game/outfit_fx.gd")
const Mastery := preload("res://game/mastery.gd")
const Perks := preload("res://game/perks.gd")
const Variants := preload("res://game/variants.gd")
const Meta := preload("res://game/meta.gd")
const Projectile := preload("res://game/projectile.gd")
const Reactions := preload("res://game/reactions.gd")
const Casts := preload("res://game/casts.gd")
const Melee := preload("res://game/melee.gd")
const Shapes := preload("res://game/shapes.gd")
const Swing := preload("res://game/swing.gd")

var perks := Perks.new()
var variants := Variants.new()
var run: Node
var casts := Casts.new()
var melee := Melee.new()
const POINT_BLANK := 42.0
## Long shot grows from point blank range up to this one.
const LONG_SHOT_REACH := 160.0
const LONG_SHOT := 0.4
const OVERFLOW := 3.0
const SPLINTER := 0.4
const CONTAGION_REACH := 48.0
const LAST_STAND_BELOW := 0.3
## Areas that keep hurting: [position, radius, damage, status, time left, time to next tick, node]
var _zones: Array = []
## Seeds waiting to burst: [place, seconds left, damage, node].
var _seeds: Array = []
var _crystal_wait := 0.0
var _turret: Node2D
var _turret_left := 0.0
var _turret_wait := 0.0
var _turret_damage := 0.0
var _crit_tries := 1
## How long a swing keeps cutting enemy shots out of the air.
const PARRY_TIME := 0.15
var _parry_left := 0.0
var _parry: Array = []


func clear() -> void:
	perks.clear()
	variants.clear()
	casts.clear()
	melee.clear()
	_zones.clear()
	_seeds.clear()
	_turret = null
	_parry_left = 0.0


## One attack of the hero's weapon towards where the hero aims.
func fire(hero: Node2D, damage: float) -> void:
	var weapon: Dictionary = hero.weapon
	var from: Vector2 = hero.position + Vector2(0, -6) + hero.aim * 10
	# A foe standing right on the hero would be behind the muzzle: the shot starts at the chest.
	if hero.target and hero.position.distance_to(hero.target.position) < hero.target.radius + 12:
		from = hero.position + Vector2(0, -6)
	var status: String = weapon["status"]
	var chance: float = weapon["chance"]
	var element: String = weapon["element"]
	Sound.play(weapon["sound"])
	hero.attack_pose(weapon["kind"] == "melee")
	# The guided run teaches without it.
	if run.mode != "tutorial":
		Mastery.attacked(self, hero, damage)
	if weapon["kind"] != "melee":
		# The harder a gun hits, the harder it kicks.
		var force := clampf(1.0 + weapon["damage"] * weapon["pellets"] / 10.0, 1.5, 5.0)
		run.feel.kick(hero.aim, force)
		hero.recoil(minf(force, 3.0))
		run.feel.casing(hero, weapon["template"])
	if weapon["kind"] == "shot":
		run.effect("fx-muzzle", from)
	match weapon["kind"]:
		"shot", "boomerang", "bounce":
			var pellets := int(weapon["pellets"])
			var spread: float = weapon["spread"]
			if run.boons.has("twin") and weapon["kind"] == "shot":
				pellets += 1
				spread = maxf(spread, 10.0)
			for i in pellets:
				var angle: float = deg_to_rad(spread) * (float(i) / (pellets - 1) - 0.5) if pellets > 1 \
					else deg_to_rad(run.random.randf_range(-0.5, 0.5) * spread)
				var shot := Projectile.new()
				var picture: String = weapon["projectile"]
				if weapon["cast"] != "" and element != "":
					picture = Data.elements[element]["proj"]
				shot.setup(picture, hero.aim.rotated(angle), weapon["speed"], damage)
				shot.position = from
				shot.life = weapon["life"]
				shot.pierce = int(weapon["pierce"])
				if run.boons.has("pierce") and weapon["kind"] == "shot" and weapon["blast"] <= 0:
					shot.pierce += 1
				shot.bounces = 2 if run.boons.has("ricochet") and weapon["kind"] == "shot" and weapon["blast"] <= 0 else 0
				if weapon["kind"] == "bounce":
					shot.bounces = 4
				shot.homing = weapon["homing"]
				shot.blast = weapon["blast"]
				shot.status = status
				shot.chance = chance
				shot.proc = weapon["proc"]
				shot.element = weapon["element"]
				shot.force = Reactions.force(weapon["knock"])
				if weapon["kind"] == "boomerang":
					shot.back_to = hero
				if weapon["kind"] == "shot" and weapon["blast"] <= 0:
					shot.set_meta("bullet", true)
				run.add_shot(shot)
		"melee":
			melee.attack(self, hero, damage)
		"sonic":
			_sonic(hero, weapon, damage)
		"beam":
			var to: Vector2 = from + hero.aim * weapon["reach"]
			# The ray stops at the first wall or crate, and wears the crate down.
			for i in int(weapon["reach"] / 6):
				var point: Vector2 = from + hero.aim * i * 6
				if run._room.blocked(point + Vector2(0, 4)):
					run.cover.hit(point + Vector2(0, 4), damage, hero.aim)
					to = point
					break
			for enemy in run.enemies():
				var centre: Vector2 = enemy.position + Vector2(0, -enemy.chest)
				if enemy.is_awake() and Geometry2D.get_closest_point_to_segment(centre, from, to).distance_to(centre) < enemy.girth + 3:
					strike(enemy, damage, Vector2.ZERO, status, chance * weapon["proc"], weapon["element"])
					_splash(enemy, weapon["element"], damage)
					_hit_effect(enemy, weapon["element"])
			run.flash_line(from, to, weapon["element"])
		"chain":
			var struck: Array = []
			var at := from
			var target: Node2D = hero.target
			while target and struck.size() <= int(weapon["pierce"]):
				var centre: Vector2 = target.position + Vector2(0, -target.chest)
				run.flash_line(at, centre, weapon["element"])
				run.effect(weapon["projectile"], centre)
				strike(target, damage * pow(0.7, struck.size()), Vector2.ZERO, status, chance * weapon["proc"], weapon["element"])
				_splash(target, weapon["element"], damage)
				struck.append(target)
				at = centre
				target = _nearest(at, 70, struck)
		"zone":
			if hero.target:
				var glyph: String = weapon["projectile"]
				if weapon["element"] != "":
					glyph = Data.elements[weapon["element"]]["glyph"]
				add_zone(hero.target.position, weapon["blast"], damage, status, chance, weapon["life"], glyph, weapon["element"], true)
		_:
			casts.cast(self, hero, weapon, damage, from)


## A wall of sound: no bullet, everyone in the cone is hit and thrown away from the hero.
func _sonic(hero: Node2D, weapon: Dictionary, damage: float) -> void:
	var reach: float = weapon["reach"]
	var half := deg_to_rad(weapon["spread"]) / 2
	var wave: AnimatedSprite2D = run.effect(weapon["projectile"], hero.position + Vector2(0, -6) + hero.aim * reach / 2)
	wave.rotation = hero.aim.angle()
	wave.scale = Vector2.ONE * reach / 64.0
	Reactions.paint(wave, weapon["projectile"], weapon["element"])
	for enemy: Node2D in run.enemies():
		var offset: Vector2 = enemy.position - hero.position
		if enemy.is_awake() and offset.length() <= reach + enemy.radius and absf(hero.aim.angle_to(offset)) <= half:
			strike(enemy, damage, offset.normalized() * Reactions.force(weapon["knock"]), weapon["status"], weapon["chance"] * weapon["proc"], weapon["element"])
			_splash(enemy, weapon["element"], damage)
	run.cover.swing(hero.position, hero.aim, reach, half, damage)


## The blow of an empty weapon: short, weak and free.
func shove(hero: Node2D, damage: float) -> void:
	Sound.play("hit")
	for enemy in run.enemies():
		var offset: Vector2 = enemy.position - hero.position
		if enemy.is_awake() and offset.length() <= 22 + enemy.radius and absf(hero.aim.angle_to(offset)) <= PI / 2:
			strike(enemy, damage, hero.aim)
	run.loot.swing(hero.position, hero.aim, 22, PI / 2)
	run.cover.swing(hero.position, hero.aim, 22, PI / 2, damage)
	var swing := Swing.new()
	swing.position = hero.position + Vector2(0, -6)
	swing.setup(Shapes.sector(22.0, PI / 2), hero.aim, Color("cfe8ff"))
	run._world.add_child(swing)


## A hit from the hero's side: rolls the critical chance and the weapon's status.
## "mine" is a blow of the weapon in the hands: only such a blow wakes its trick.
func strike(enemy: Node2D, damage: float, push: Vector2, status := "", chance := 0.0, element := "", sure := false, mine := true) -> void:
	if enemy.hp <= 0:
		return
	# A shielded boss only rings: no numbers, no stop, nothing to leech.
	if enemy.is_boss and enemy.guarded():
		Sound.play("clang")
		run.effect("dec-fx-spark", enemy.position + Vector2(0, -enemy.chest))
		return
	var hero: Node2D = run.hero()
	var frozen: bool = enemy.status.active.has("freeze")
	var critical := sure or _roll_crit(hero.crit)
	var dealt := damage * (2.0 if critical else 1.0)
	# A heavy blow breaks what is frozen.
	var broke: bool = enemy.status.active.has("freeze") and push.length() >= Reactions.force(Reactions.HEAVY_KNOCK) - 0.01
	if broke:
		enemy.status.active.erase("freeze")
		dealt *= Reactions.SHATTER
		_name_reaction("shatter", enemy)
		run.effect("fx-react-shatter", enemy.position + Vector2(0, -enemy.chest))
		Sound.play("hit")
	var poison: int = enemy.status.active["poison"]["stacks"] if enemy.status.active.has("poison") else 0
	var mark: String = enemy.aura
	var reaction: String = enemy.touch(element)
	if reaction != "":
		run.reacted += 1
	var catalyst := 1.4 if run.boons.has("catalyst") else 1.0
	match reaction:
		"melt":
			dealt *= Reactions.MELT * catalyst
		"steam":
			dealt *= Reactions.STEAM * catalyst
	if run.boons.has("lasting") and element != "" and enemy.aura == element:
		enemy.aura_left = Reactions.AURA_TIME * 2.0
	if run.boons.has("pointblank") and hero.position.distance_to(enemy.position) < POINT_BLANK + enemy.radius:
		dealt *= 1.35
	if run.boons.has("longshot"):
		var far := hero.position.distance_to(enemy.position)
		dealt *= 1.0 + LONG_SHOT * clampf(inverse_lerp(POINT_BLANK, LONG_SHOT_REACH, far), 0.0, 1.0)
	if run.boons.has("ambush") and hero.ambush_left > 0:
		dealt *= 1.3
	if run.boons.has("frostbite") and frozen:
		dealt *= 1.5
	if run.boons.has("laststand") and hero.hp < hero.max_hp * LAST_STAND_BELOW:
		dealt *= 1.4
	match element:
		"shadow":
			if enemy.full_hp > 0 and enemy.hp < enemy.full_hp * Reactions.SHADOW_BELOW:
				dealt *= Reactions.SHADOW
		"arcane":
			if enemy.is_boss or enemy.cost >= 4:
				dealt *= Reactions.ARCANE
	var trick: String = hero.weapons[hero.slot] if mine and Perks.ALL.has(hero.weapons[hero.slot]) else ""
	if trick != "":
		perks.combat = self
		dealt *= perks.bonus(trick, enemy)
	var before: float = enemy.hp
	enemy.hit(dealt, push)
	dealt = minf(before - enemy.hp, before)
	run.dealt += dealt
	if enemy.hp <= 0 and enemy.is_boss:
		run.feel.stop(0.08)
		run.feel.shake(0.3, 3.0)
	else:
		run.feel.stop(0.03 if enemy.hp <= 0 or critical else 0.015)
		if critical:
			run.buzz(15)
		if enemy.hp <= 0 or critical:
			run.feel.shake(0.08, 1.0)
	if Meta.setting("numbers"):
		run.number(enemy.position + Vector2(0, -enemy.top), dealt, critical)
	if enemy.radius >= 12.5:
		run.effect("fx-sparks", enemy.position + Vector2(0, -enemy.chest))
		run.effect("dec-fx-spark", enemy.position)
	Sound.play("clang" if enemy.radius >= 12.5 else "hit")
	run.effect("cr-x-kill" if enemy.hp <= 0 else "cr-x-crit" if critical else "cr-x-hit", enemy.position + Vector2(0, -enemy.chest))
	if critical:
		Sound.play("crit")
		run.effect("fx-crit", enemy.position + Vector2(0, -enemy.top))
	if trick != "":
		perks.after(trick, enemy, dealt, critical)
	if status != "" and run.random.randf() < chance:
		enemy.afflict(status)
	if run.boons.has("fire") and run.random.randf() < 0.3:
		enemy.afflict("burn")
	if hero.lifesteal > 0:
		hero.drain(dealt * hero.lifesteal, "lifesteal")
	if reaction != "":
		_react(reaction, enemy, damage * catalyst, poison, mark if element == "air" else element)
		if run.boons.has("contagion"):
			_spread(enemy, mark if element == "air" else element)
		if run.boons.has("overflow"):
			hero.energy = minf(hero.energy + OVERFLOW, hero.max_energy)
	# Only the weapon's own blow works the trick of its element, so tricks never feed themselves.
	if mine:
		_trick(element, enemy, damage, dealt)


## What an element without a partner does on top of the hit.
func _trick(element: String, enemy: Node2D, damage: float, dealt: float) -> void:
	var centre: Vector2 = enemy.position + Vector2(0, -enemy.chest)
	match element:
		"holy":
			if run.random.randf() < Reactions.HOLY_CHANCE:
				run.effect("fx-strike-light", enemy.position + Vector2(0, -44))
				run.effect("fx-holy-nova", centre)
				run.hero().drain(Reactions.SMITE_HEAL, "holy")
				_share(enemy.position, Reactions.SMITE_REACH, damage * Reactions.SMITE)
		"shadow":
			if enemy.hp > 0 and not enemy.is_boss and enemy.hp < enemy.full_hp * Reactions.REAP_BELOW:
				run.word(centre + Vector2(0, -enemy.chest - 8), "REAPED", Reactions.ELEMENT_COLORS["shadow"])
				run.effect("fx-shadow-nova", centre)
				strike(enemy, enemy.hp + enemy.shield, Vector2.ZERO, "", 0.0, "", false, false)
		"arcane":
			var runes: int = enemy.get_meta(&"runes", 0) + 1
			enemy.set_meta(&"runes", runes % Reactions.RUNES)
			if runes >= Reactions.RUNES:
				run.effect("fx-arcane-nova", centre)
				run.feel.shake(0.08, 1.5)
				Sound.play("magic")
				_share(enemy.position, Reactions.RUNE_REACH, damage * Reactions.RUNE_BURST)
			else:
				run.effect("fx-arcane-glyph", enemy.position)
		"plasma":
			var struck: Array = [enemy]
			var from: Vector2 = enemy.position
			var at := centre
			for i in Reactions.PLASMA_JUMPS:
				var next := _nearest(from, Reactions.PLASMA_REACH, struck)
				if not next:
					break
				struck.append(next)
				from = next.position
				var to: Vector2 = next.position + Vector2(0, -next.chest)
				run.flash_line(at, to, "plasma")
				at = to
				run.effect("fx-plasma-hit", to)
				strike(next, damage * Reactions.PLASMA, Vector2.ZERO, "", 0.0, "", false, false)
		"void":
			_rift(enemy, dealt)
		"blood":
			if enemy.hp <= 0:
				run.effect("fx-blood-nova", centre)
				run.feel.shake(0.1, 2.0)
				run.hero().drain(Reactions.GORE_HEAL, "blood")
				_share(enemy.position, Reactions.GORE_REACH, damage * Reactions.GORE, "bleed")


## A rift opens under the one struck and feeds on every further hit until it bursts.
func _rift(enemy: Node2D, dealt: float) -> void:
	var rift: Dictionary = enemy.get_meta(&"rift", {})
	if not rift.is_empty():
		rift["store"] += dealt * Reactions.RIFT_SHARE
		return
	rift = {"at": enemy.position, "store": dealt * Reactions.RIFT_SHARE}
	enemy.set_meta(&"rift", rift)
	var mark: AnimatedSprite2D = casts._mark(run, "void", rift["at"], Reactions.RIFT_REACH)
	# By number: the one struck may well be gone before the rift bursts.
	var struck := enemy.get_instance_id()
	casts._after(Reactions.RIFT_TIME, func() -> void:
		casts._drop(mark)
		if is_instance_id_valid(struck):
			instance_from_id(struck).remove_meta(&"rift")
		run.effect("fx-void-nova", rift["at"])
		run.feel.shake(0.12, 2.5)
		Sound.play("dark")
		for other: Node2D in run.enemies():
			var away: float = rift["at"].distance_to(other.position)
			if other.is_awake() and away <= Reactions.RIFT_REACH + other.radius:
				# The push points inward: the rift drags them to its middle.
				var pull: Vector2 = other.position.direction_to(rift["at"]) * minf(away / 60.0, 1.0)
				strike(other, rift["store"], pull, "slow", 1.0, "", false, false))


## Everyone within reach of a spot takes a share of a trick, without setting off another.
func _share(at: Vector2, reach: float, damage: float, status := "") -> void:
	for other: Node2D in run.enemies():
		if other.is_awake() and at.distance_to(other.position) <= reach + other.radius:
			strike(other, damage, Vector2.ZERO, status, 1.0, "", false, false)


## The element of a reaction settles on the unmarked around it, ready for the next one.
func _spread(from: Node2D, element: String) -> void:
	for other: Node2D in run.enemies():
		if other != from and other.is_awake() and other.aura == "" and from.position.distance_to(other.position) <= CONTAGION_REACH + other.radius:
			other.touch(element)
			if other.aura == element:
				run.flash_line(from.position + Vector2(0, -from.chest), other.position + Vector2(0, -other.chest), element)


func _name_reaction(reaction: String, enemy: Node2D) -> void:
	run.word(enemy.position + Vector2(0, -enemy.top - 8), Reactions.NAMES[reaction], Reactions.TINTS[reaction])


## The splash of a water weapon around the one it struck.
func _splash(centre: Node2D, element: String, damage: float) -> void:
	if element != "water":
		return
	run.effect("fx-water-nova", centre.position + Vector2(0, -centre.chest))
	for other: Node2D in run.enemies():
		if other != centre and other.is_awake() and centre.position.distance_to(other.position) <= Reactions.SPLASH_RADIUS + other.radius:
			strike(other, damage * Reactions.SPLASH, centre.position.direction_to(other.position) * 0.3, "wet", 1.0, element, false, false)


## Everyone within reach of a spot takes a share of a hit.
func _blast(at: Vector2, reach: float, damage: float, status := "", chance := 0.0) -> void:
	for other: Node2D in run.enemies():
		if other.is_awake() and at.distance_to(other.position) <= reach + other.radius:
			strike(other, damage, at.direction_to(other.position), status, chance, "", false, false)


## What two elements on one enemy do, beyond the hit that set them off.
func _react(reaction: String, enemy: Node2D, damage: float, poison: int, carried := "") -> void:
	var centre: Vector2 = enemy.position + Vector2(0, -enemy.chest)
	_name_reaction(reaction, enemy)
	match reaction:
		"freeze":
			enemy.afflict("freeze")
			run.effect("fx-react-freeze", centre)
			Sound.play("shield")
		"melt":
			run.effect("fx-react-melt", centre)
			run.effect("fx-smoke2", centre)
			Sound.play("fireball")
		"current":
			Sound.play("lightning")
			# The one struck and every wet enemy near it.
			for other: Node2D in run.enemies():
				if other != enemy and not (other.is_awake() and other.aura == "water" and other.position.distance_to(enemy.position) <= Reactions.CURRENT_REACH):
					continue
				var at: Vector2 = other.position + Vector2(0, -other.chest)
				if other != enemy:
					run.flash_line(centre, at, "storm")
				other.aura = ""
				other.status.active.erase("wet")
				other.queue_redraw()
				run.effect("fx-react-current", at)
				strike(other, damage * Reactions.CURRENT, Vector2.ZERO, "shock", 1.0, "", false, false)
		"steam":
			Sound.play("fireball")
			for i in 3:
				run.effect("fx-react-steam", centre + Vector2((i - 1) * 16, -6 * (i % 2)))
			# The cloud slows everyone in it.
			for other: Node2D in run.enemies():
				if other.is_awake() and enemy.position.distance_to(other.position) <= Reactions.STEAM_REACH + other.radius:
					other.afflict("slow")
		"toxic":
			enemy.status.active.erase("poison")
			Sound.play("explosion")
			run.effect("fx-react-toxic", centre)
			run.effect("fx-explosion", centre)
			_blast(enemy.position, Reactions.BLAST_REACH, damage * (Reactions.TOXIC + Reactions.TOXIC_STACK * poison))
		"swirl":
			Sound.play("teleport")
			Reactions.paint(run.effect("fx-react-vortex", centre), "fx-react-vortex", carried)
			run.effect(Data.elements[carried]["nova"], centre)
			var status: String = Reactions.SWIRL_STATUS.get(carried, "")
			for other: Node2D in run.enemies():
				if other != enemy and other.is_awake() and enemy.position.distance_to(other.position) <= Reactions.SWIRL_REACH + other.radius:
					# The wind blows its own mark off before the carried one lands.
					if other.aura == "air":
						other.aura = ""
					run.flash_line(centre, other.position + Vector2(0, -other.chest), carried)
					strike(other, damage * Reactions.SWIRL, Vector2.ZERO, status, 1.0 if status != "" else 0.0, carried, false, false)
		"superconduct":
			enemy.afflict("conduct")
			Sound.play("lightning")
			run.effect("fx-react-conduct", centre)
		"seed":
			var node: AnimatedSprite2D = run._sprite("fx-react-seed", enemy.position + Vector2(enemy.radius + 8, -2))
			node.z_index = 5
			_seeds.append([enemy.position, Reactions.SEED_TIME, damage * Reactions.SEED, node])
		"crystal":
			run.effect("fx-react-crystal", centre)
			if _crystal_wait <= 0:
				_crystal_wait = Reactions.CRYSTAL_WAIT
				run.hero().shield(Reactions.CRYSTAL_SHIELD)
				Sound.play("shield")
		"overload":
			Sound.play("explosion")
			run.feel.shake(0.12, 2.0)
			run.effect("fx-react-overload", centre)
			for other: Node2D in run.enemies():
				if other.is_awake() and enemy.position.distance_to(other.position) <= Reactions.OVERLOAD_REACH + other.radius:
					var away: Vector2 = enemy.position.direction_to(other.position) if other != enemy else run.hero().position.direction_to(enemy.position)
					strike(other, damage * Reactions.OVERLOAD, away * Reactions.force(9), "", 0.0, "", false, false)


## What happens when a projectile meets an enemy, or runs out ("enemy" is null).
func on_hit(shot: Node2D, enemy: Node2D) -> void:
	if shot.blast <= 0:
		strike(enemy, shot.damage, shot.velocity.normalized() * shot.force, shot.status, shot.chance * shot.proc, shot.element, false, not shot.has_meta(&"echo"))
		Sound.play("arrow")
		_hit_effect(enemy, shot.element)
		_splash(enemy, shot.element, shot.damage)
		if run.boons.has("splinters") and shot.has_meta("bullet") and enemy.hp <= 0:
			_splinter(shot, enemy)
		if shot.has_meta("hook"):
			melee.reel(run, enemy)
		if shot.impact_sprite() != "":
			run.effect(shot.impact_sprite(), shot.position)
		var extra: String = {"plasma": "fx-plasmabolt", "beam": "fx-railshot", "sniper": "fx-railshot"}.get(run.hero().weapon["template"], "")
		if extra != "":
			run.effect(extra, enemy.position + Vector2(0, -enemy.chest))
		return
	shot.pierce = 0
	Sound.play("explosion")
	run.feel.shake(0.12, 2.0)
	run.effect("fx-flash", shot.position)
	if shot.element == "plasma" or shot.element == "storm":
		run.effect("fx-emp", shot.position)
	elif shot.element == "poison" or shot.element == "nature":
		run.effect("fx-nano", shot.position)
	run.effect(Data.elements[shot.element]["nova"] if shot.element != "" else "fx-explosion", shot.position)
	run.effect("fx-expl-48" if shot.blast > 32 else "fx-expl-32p" if shot.element == "plasma" else "fx-expl-32" if shot.blast > 20 else "fx-expl-16", shot.position)
	run.effect("fx-smoke2", shot.position)
	run._lay("dec-st-scorch", shot.position)
	run.cover.hit_area(shot.position, shot.blast, shot.damage)
	for other in run.enemies():
		if other.is_awake() and shot.position.distance_to(other.position + Vector2(0, -other.chest)) <= shot.blast + other.radius:
			strike(other, shot.damage, shot.position.direction_to(other.position) * shot.force, shot.status, shot.chance, shot.element)
	shot.blast = 0


## A bullet that killed breaks into three small ones that fly on.
func _splinter(from: Node2D, killed: Node2D) -> void:
	for turn: float in [-0.7, 0.0, 0.7]:
		var shot := Projectile.new()
		shot.setup(from.picture, from.velocity.normalized().rotated(turn), from.velocity.length(), from.damage * SPLINTER)
		shot.position = from.position
		shot.life = 0.35
		shot.element = from.element
		shot.scale = Vector2(0.7, 0.7)
		shot._hit.append(killed)
		run.add_shot(shot)


func _hit_effect(enemy: Node2D, element: String) -> void:
	var sprite: String = Data.elements[element]["hit"] if element != "" else "fx-hit"
	run.effect(sprite, enemy.position + Vector2(0, -enemy.chest))


## The colour of each hero's ability, on the floor where it strikes.
const ABILITY_COLORS := {"knight": Color("ffd24a"), "mage": Color("b47bff"), "archer": Color("7cf07f"),
	"rogue": Color("ff5c8a"), "priest": Color("fff0a0"), "engineer": Color("4fd8ff")}


var _turret_suit := ""


## An outfit's turret and the light drawn over it: it rises, waits, and kicks at each shot.
func _dress_turret(turret: AnimatedSprite2D, light: String, here: Vector2) -> void:
	var base := _turret_suit.trim_suffix("-idle")
	var part := turret
	if light != "":
		part = AnimatedSprite2D.new()
		part.offset = turret.offset
		var glow := CanvasItemMaterial.new()
		glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		part.material = glow
		turret.add_child(part)
	part.sprite_frames = SpriteLibrary.animations({"appear": base + "-appear" + light, "idle": base + "-idle" + light,
		"shoot": base + "-shoot" + light}, ["appear", "shoot"])
	part.animation_finished.connect(part.play.bind(&"idle"))
	part.play(&"appear")


func add_zone(at: Vector2, radius: float, damage: float, status: String, chance: float, time: float, sprite: String, element := "", mine := false) -> void:
	var node: AnimatedSprite2D = run.marker(sprite, at)
	node.scale = Vector2.ONE * radius * 2 / SpriteLibrary.entry(sprite)["width"]
	_zones.append([at, radius, damage, status, chance, time, 0.0, node, element, mine])


## The glyph of the last zone, thinned where the floor already shows its reach.
func faint_zone() -> void:
	_zones.back()[7].modulate.a = 0.3


func ability(hero: Node2D, scale: float) -> void:
	var row: Dictionary = hero.ability
	var damage: float = row["damage"] * scale * (1.25 if row["passive"] == "tinker" else 1.0)
	var here: Vector2 = hero.position
	# Sound and picture of each hero's ability.
	Sound.play({"knight": "shield", "mage": "fireball", "archer": "bow", "rogue": "teleport", "priest": "holy", "engineer": "summon"}[row["id"]])
	var flash := Skins.effect(row["id"], "flash")
	var burst: AnimatedSprite2D = run.effect(flash if flash != "" else {"knight": "hero-impact", "mage": "hero-meteor", "archer": "hero-tornado", "rogue": "hero-portal",
		"priest": "hero-sunstrike", "engineer": "hero-stormball"}[row["id"]], here)
	# The archer's whirl would hide the whole fight at its own size.
	if row["id"] == "archer" and flash == "":
		burst.scale = Vector2.ONE * 0.45
	var color: Color = ABILITY_COLORS[row["id"]]
	if Variants.ALL.has(row["id"]) and row["kind"] == Variants.ALL[row["id"]]["kind"]:
		variants.cast(self, hero, row, damage)
		return
	match row["kind"]:
		"nova", "holy":
			var wave := Skins.effect(row["id"], {"knight": "bash", "mage": "wave", "priest": "holywave"}.get(row["id"], ""))
			run.effect(wave if wave != "" else "fx-shockwave" if row["id"] == "knight" else "fx-arcane-nova" if row["id"] == "mage" else "hero-nova", here)
			var heavy: bool = row["id"] == "knight"
			run.impact(here, row["radius"], color, {"cracked": heavy}, 1.0 if heavy else 0.8)
			# The bash of a shield throws back whoever it reaches.
			_burst(here, row["radius"], damage, row["status"], 1.0, "", false, Reactions.force(14) if heavy else 1.0)
			if row["kind"] == "holy":
				hero.heal(hero.max_hp * 0.25)
				run.effect("fx-heal", here + Vector2(0, -10))
		"rain":
			var at: Vector2 = hero.target.position if hero.target else here + hero.aim * 60
			run.impact(at, row["radius"], color, {"hold": 2.0, "rain": true}, 0.6)
			add_zone(at, row["radius"], damage, row["status"], 1.0, 2.0, "fx-storm-glyph")
			# The falling arrows are its picture; the glyph would hide the fight.
			_zones.back()[7].visible = false
			var rain := Skins.effect(row["id"], "rain")
			if rain != "":
				run.effect(rain, at)
		"dash":
			var step := Skins.effect(row["id"], "shadowstep")
			run.effect(step if step != "" else "hero-shadow", here)
			hero.blink(hero.aim * 70)
			run.impact(hero.position, row["radius"], color, {"trail": here - hero.position, "cracked": true})
			_burst(hero.position, row["radius"], damage, row["status"])
		"turret":
			if _turret:
				_turret.queue_free()
			_turret_suit = Skins.effect(row["id"], "turret-idle")
			_turret = run.marker(_turret_suit if _turret_suit != "" else "gun-plasma", here)
			if _turret_suit != "":
				_dress_turret(_turret, "", here)
				_dress_turret(_turret, "-light", here)
			_turret_left = 10.0
			_turret_damage = damage
			# Its reach, shown as it is set down.
			run.impact(here, 150.0, color, {"hold": 0.5, "outline": true}, 0.0)
			run.effect("fx-holo", here)
			run.effect("fx-nano", here)


func step(delta: float) -> void:
	_crystal_wait -= delta
	casts.step(self, delta)
	variants.step(self, delta)
	melee.step(delta)
	for seed: Array in _seeds.duplicate():
		seed[1] -= delta
		if seed[1] <= 0:
			_seeds.erase(seed)
			seed[3].queue_free()
			Sound.play("explosion")
			run.effect("fx-nature-nova", seed[0])
			_blast(seed[0], Reactions.BLAST_REACH, seed[2])
	# Water in the room wets whoever comes to it unmarked; it never sets a reaction off by itself.
	for enemy: Node2D in run.enemies():
		if enemy.aura == "" and enemy.is_awake() and run._room.wets(enemy.position):
			enemy.touch("water")
	if _parry_left > 0:
		_parry_left -= delta
		melee.cut(run, _parry[0].position, _parry[1], _parry[2], _parry[3])
	for zone: Array in _zones.duplicate():
		zone[5] -= delta
		zone[6] -= delta
		if zone[6] <= 0:
			zone[6] = 0.5
			_burst(zone[0], zone[1], zone[2], zone[3], zone[4], zone[8], zone[9])
		if zone[5] <= 0:
			_zones.erase(zone)
			zone[7].queue_free()
	if _turret:
		_turret_left -= delta
		_turret_wait -= delta
		var target := _nearest(_turret.position, 150, [])
		if target and _turret_wait <= 0:
			_turret_wait = 0.4
			var shot := Projectile.new()
			var direction := _turret.position.direction_to(target.position + Vector2(0, -target.chest))
			shot.setup("bullet", direction, 260, _turret_damage)
			shot.position = _turret.position
			if _turret_suit != "":
				shot.position.x += Skins.MUZZLES.get(Skins.outfit(run.hero().id), 0.0) * (-1.0 if direction.x < 0 else 1.0)
			if _turret_suit == "":
				_turret.rotation = direction.angle()
			else:
				# A drawn turret turns about, it does not tip over.
				for part: AnimatedSprite2D in [_turret] + _turret.get_children():
					part.flip_h = direction.x < 0
					part.frame = 0
					part.play(&"shoot")
			run.add_shot(shot)
		if _turret_left <= 0:
			_turret.queue_free()
			_turret = null


func _burst(at: Vector2, radius: float, damage: float, status: String, chance := 1.0, element := "", mine := false, push := 1.0) -> void:
	if element == "":
		element = Reactions.OF_STATUS.get(status, "")
	for enemy in run.enemies():
		if enemy.is_awake() and at.distance_to(enemy.position) <= radius + enemy.radius:
			strike(enemy, damage, at.direction_to(enemy.position) * push, status, chance, element, false, mine)


func _nearest(at: Vector2, reach: float, skip: Array) -> Node2D:
	var result: Node2D = null
	var best := reach
	for enemy: Node2D in run.enemies():
		var distance := at.distance_to(enemy.position)
		if enemy.is_awake() and enemy.hp > 0 and distance < best and not skip.has(enemy):
			best = distance
			result = enemy
	return result


## Pseudo-random crits: the chance grows with every miss, so droughts stay short.
func _roll_crit(chance: float) -> bool:
	if run.random.randf() < crit_step(chance) * _crit_tries:
		_crit_tries = 1
		return true
	_crit_tries += 1
	return false


## The per-miss increment whose long-run crit rate equals "chance".
static func crit_step(chance: float) -> float:
	var low := 0.0
	var high := chance
	for i in 24:
		var middle := (low + high) / 2
		var expected := 0.0
		var missed := 1.0
		var n := 1
		while missed > 0.000001 and n < 4000:
			var now := minf(middle * n, 1.0)
			expected += missed * now * n
			missed *= 1.0 - now
			n += 1
		if 1.0 / expected > chance:
			high = middle
		else:
			low = middle
	return (low + high) / 2
