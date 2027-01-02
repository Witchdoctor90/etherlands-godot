extends CharacterBody2D

const Mastery := preload("res://game/mastery.gd")
const Rim := preload("res://game/rim.gd")
const Reactions := preload("res://game/reactions.gd")
const Altar := preload("res://game/altar.gd")
const Variants := preload("res://game/variants.gd")
const Skins := preload("res://game/skins.gd")
const Meta := preload("res://game/meta.gd")
signal died
signal perfected
signal hurt_taken
## Harm that goes on and on has just been felt.
signal burnt
signal landed

const SHOVE_TIME := 0.45
const DODGE_TIME := 0.25
const DODGE_COOLDOWN := 0.9
const AMBUSH_TIME := 1.5
## A press this much too early is remembered and happens as soon as it can.
const BUFFER := 0.12
## The dash still protects this long after it ends.
const DODGE_GRACE := 0.05
## A blow that lands this soon after the dash began was dodged at the last moment.
const PERFECT_WINDOW := 0.1
const PERFECT_REST := 2.5
const PERFECT_ENERGY := 8.0
## A combo is forgotten after this long without the next hit; a dash does not count.
const COMBO_PAUSE := 0.6
## The breath after a finisher, as a share of the weapon's usual wait.
const FINISH_REST := 1.35
## Guns that fire several shots at one press: shots and the seconds between them.
## Casts that paint a circle, about the hero or under a foe.
const CIRCLES := ["ring", "strike", "rain", "meteor"]
## The free first strike of a circle costs a longer rest than a called one.
const OPENING_REST := 1.5
const VOLLEYS := {"double": [2, 0.18], "burst": [3, 0.08]}
## A minigun starts slow and ends faster than its number says, after this long held.
const SPIN_FROM := 0.4
const SPIN_TO := 1.35
const SPIN_TIME := 1.5
## A blow that would kill a hero with more than this share of health leaves 1 HP.
const LAST_CHANCE := 0.25
const LAST_CHANCE_SAFE := 1.0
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
## Two slots for weapons; the second starts empty. "slot" is the one in the hands.
var weapons: Array[String] = ["", ""]
var levels: Array[int] = [0, 0]
## The attack wait left on the weapon that is not in the hands, by slot.
var waits: Array = [0.0, 0.0]
var slot := 0
## Share of an attack's energy the hero pays.
var energy_scale := 1.0
## Share of every healing that gets through.
var heal_scale := 1.0
## What blows and time give back in a fight, as shares of full health: so much a second, and so
## much saved up for a burst. Without this a wide weapon with lifesteal could not be killed.
const DRAIN_PACE := 0.02
const DRAIN_STORE := 0.06
var _drain := DRAIN_STORE
## Health given back in this run by where it came from, for the journal.
var healed := {}
## Tells whether a straight line is free; set by the room.
var sight := Callable()
var ability: Dictionary
var ability_wait := 0.0
var aim := Vector2.RIGHT
## How far off a boss's part is still aimed at.
const PART_AIM := 300.0
var target: Node2D
## Damage multiplier from level and talents.
var power := 1.0
## Passive items collected this run.
var items: Array[String] = []
## Whose blow cost health last.
var last_blow := ""
var magnet := 0.0
var greed := 0.0
var rate_bonus := 0.0
var cooldown_cut := 0.0
var block_time := 0.0
var regen := 0.0
var energy_regen := 0.0
## The hit of the melee combo being struck: 0, 1 and then 2, the finisher.
var combo := 0
## The blow in the making is thrown out of a dash.
var dash_strike := false
var _combo_left := 0.0
## Attacks gathered towards the special of a mastered weapon.
var charge := 0
var _speed_boost := 0.0
var _power_boost := 0.0
var _step_wait := 0.0
var _blind_left := 0.0
var _pose_left := 0.0
## Shots already fired of the volley in the making.
## Set on taking a circle weapon in hand: its first cast needs no button.
var _opening := false
## The weapon taken up was rested, so its first strike can go this very moment.
var _rested := false
var _volley := 0
var _spin := 0.0
var _smoke := AnimatedSprite2D.new()
var _glide := Vector2.ZERO
var _glide_left := 0.0
var _aura := AnimatedSprite2D.new()
var _boost_left := 0.0
var _shield_left := 0.0
var _burn_wait := 0.0
var _dodge_left := -1.0
var _dodge_buffer := 0.0
var _buffer_direction := Vector2.ZERO
var _recoil := 0.0
var _cooldown := 0.0
## Set by the trainer of debug builds only; never saved.
var cheat_invincible := false
var cheat_damage := 1.0
var cheat_speed := 1.0
## Share of the usual rest between two dashes.
var dash_scale := 1.0
## Time left of the stronger blows that follow a dash.
var ambush_left := 0.0
## One hit is waiting to be swallowed.
var aegis := false
## What drags the hero along for this frame; a dash breaks free of it.
var drag := Vector2.ZERO
var _hurt_left := 0.0
var _perfect_wait := 0.0
## The first shot after a dash hits harder, until it is spent.
## Seconds of the hurry a long combo gives.
var rush_left := 0.0
var _shot_left := 0.0
var _slow_left := 0.0
var _icy := 0.0
var _slide := Vector2.ZERO
var _cast_left := 0.0
var _block_wait := 0.0
var _dodge_direction := Vector2.RIGHT
var _sprite := AnimatedSprite2D.new()
var _gun := Sprite2D.new()
## The glow of a rare outfit, drawn over the body; it grows with the kills in a row.
var _light := AnimatedSprite2D.new()
var _charm := Sprite2D.new()
var _charm_turn := 0.0
## 0..1: how much of the glow is asked for, and how much is on show.
var glow := 0.0
var _glow := 0.0
var _turning := 0.0
var _use_left := 0.0
var _trail_wait := 0.0
## Size of a weapon in hand against how the pack draws it, and how long its own action lasts.
const GUN_SIZE := 0.75
## Larger than the pack draws them: a third more, so that a hero reads beside the bosses.
const SIZE := 4.0 / 3.0
const USE_TIME := 0.4


## Damage taken in this run, for the statistics.
var taken := 0.0


func setup(hero_id: String) -> void:
	id = hero_id
	var row: Dictionary = Data.heroes[id]
	ability = Variants.ability(id, Data.abilities[id])
	var level := Talents.level_bonus()
	max_hp = roundf(row["hp"] * (1.0 + level + Talents.total(id, "hp") + Altar.total("hp") + Altar.deep()))
	hp = max_hp
	max_energy = row["energy"] * (1.0 + Talents.total(id, "energy") + Altar.total("energy"))
	energy = max_energy
	speed = row["speed"] * (1.0 + level + Talents.total(id, "speed"))
	armor = row["armor"] + Talents.total(id, "armor") + Altar.total("armor")
	crit = row["crit"] + Talents.total(id, "crit") + (0.1 if ability["passive"] == "eagle" else 0.0)
	lifesteal = Talents.total(id, "lifesteal")
	power = 1.0 + level + Talents.total(id, "damage") + Altar.total("damage") + Altar.deep()
	# The feet stay where they stood.
	_sprite.scale = Vector2(SIZE, SIZE)
	_sprite.position.y = 5.0 - 13.0 * SIZE
	_sprite.animation_changed.connect(_stand)
	_sprite.add_child(_light)
	wear_outfit()
	_sprite.play(&"idle")
	add_child(_sprite)
	Rim.dress(_sprite, Rim.HERO, true)
	wear_dye(Color.TRANSPARENT if Skins.outfit(id) != "" else Skins.dye(id))
	_stand()
	cooldown_cut = Talents.total(id, "cooldown")
	block_time = Talents.total(id, "block")
	regen = Talents.total(id, "regen")
	energy_regen = 2.0 if ability["passive"] == "overflow" else 1.0
	equip(row["weapon"])
	_gun.scale = Vector2(GUN_SIZE, GUN_SIZE)
	add_child(_gun)
	_charm.scale = Vector2(GUN_SIZE, GUN_SIZE)
	add_child(_charm)
	_smoke.sprite_frames = SpriteLibrary.animations({"idle": "fx-spinup"})
	_smoke.visible = false
	add_child(_smoke)
	_smoke.play(&"idle")
	_aura.position.y = -26
	_aura.visible = false
	add_child(_aura)
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 5
	add_child(shape)
	collision_layer = 2
	# Walls and ponds.
	collision_mask = 1 | 8


## Builds the hero's animations from what they are dressed in.
func wear_outfit() -> void:
	var map := {}
	var lights := {}
	for animation: String in ["idle", "run", "dodge", "death", "ability", "attack", "shoot", "hit", "revive"]:
		map[animation] = Skins.strip(id, animation)
		var light := Skins.light(map[animation])
		if light != "":
			lights[animation] = light
	var once := ["dodge", "death", "ability", "attack", "shoot", "hit", "revive", "transform"]
	if Skins.turning(id) != "" and not Skins.second:
		map["transform"] = Skins.turning(id)
	_sprite.sprite_frames = SpriteLibrary.animations(map, once)
	_light.sprite_frames = SpriteLibrary.animations(lights, once)
	_charm.texture = null
	_sprite.play(&"idle")


## The glow follows the body frame by frame, and the charm hangs from the weapon.
func _process(delta: float) -> void:
	_glow = move_toward(_glow, glow, delta * (1.5 if glow > _glow else 0.5))
	_light.visible = _glow > 0.0 and _light.sprite_frames.has_animation(_sprite.animation)
	if _light.visible:
		if _light.animation != _sprite.animation:
			_light.animation = _sprite.animation
		_light.frame = _sprite.frame
		_light.offset = _sprite.offset
		_light.flip_h = _sprite.flip_h
		_light.self_modulate.a = _glow
	var charm: String = Skins.CHARMS.get(Skins.outfit(id), "")
	_charm.visible = charm != "" and _gun.visible
	if _charm.visible:
		var data := SpriteLibrary.entry(charm)
		_charm.texture = SpriteLibrary.frame(charm, int(Time.get_ticks_msec() / 1000.0 * data["fps"]) % int(data["frames"]))
		_charm.offset = Vector2(0, data["height"] / 2.0)
		_charm.position = _gun.position + Vector2(0, 1)
		# It lags behind the one who runs.
		_charm_turn = lerpf(_charm_turn, clampf(velocity.x / 260.0, -0.9, 0.9), minf(delta * 8.0, 1.0))
		_charm.rotation = _charm_turn


## Into the second form of a mythic outfit: the strip draws the whole change, then the new body stands.
func turn() -> void:
	if Skins.turning(id) == "" or Skins.second or not is_alive():
		return
	var data := SpriteLibrary.entry(Skins.turning(id))
	_turning = float(data["frames"]) / float(data["fps"])
	_pose(&"transform", _turning)
	_gun.hide()
	Sound.play("levelup")


## The pack draws some strips on a wider canvas than others: the feet stay where they are.
func _stand() -> void:
	if _sprite.sprite_frames and _sprite.sprite_frames.has_animation(_sprite.animation):
		var frame := _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0)
		if frame:
			_sprite.offset.y = 13.0 - frame.get_height() / 2.0


## Where the near hand of the frame on show is, as the pack marks it.
func _hand() -> Vector2:
	var strip := Skins.strip(id, _sprite.animation)
	var data := SpriteLibrary.entry(strip)
	var hands: Array = data.get("hands", [])
	if _sprite.frame >= hands.size():
		return Vector2(0, -8)
	var near: Array = hands[_sprite.frame][0]
	var at := Vector2(near[0], near[1]) / float(data.get("density", 1.0)) - Vector2(data["width"], data["height"]) / 2.0
	if _sprite.flip_h:
		at.x = -at.x
	return (at + _sprite.offset) * SIZE + _sprite.position


## Holds the weapon by its grip and runs its own frames: at rest, or through a shot or a swing.
func _hold_gun(delta: float) -> void:
	_gun.position = _hand() + aim * (2.0 - _recoil)
	_gun.rotation = aim.angle()
	_gun.flip_v = aim.x < 0
	var name: String = weapon["id"]
	_use_left -= delta
	if _use_left > 0 and SpriteLibrary.has(name + "-use"):
		name += "-use"
	var data := SpriteLibrary.entry(name)
	var count := int(data["frames"])
	var index := int((USE_TIME - _use_left) / USE_TIME * count) if _use_left > 0 else int(Time.get_ticks_msec() / 1000.0 * data["fps"])
	_gun.texture = SpriteLibrary.frame(name, clampi(index, 0, count - 1) if _use_left > 0 else index % maxi(count, 1))
	var grip: Array = data.get("grip", [])
	_gun.offset = (Vector2(data["width"], data["height"]) / 2.0 - Vector2(grip[0], grip[1]) / float(data.get("density", 1.0))) if grip.size() == 2 else Vector2.ZERO


func equip(weapon_id: String) -> void:
	# A new weapon in the slot starts ready; changing hands keeps each one's own wait.
	if weapons[slot] != weapon_id:
		waits[slot] = 0.0
		_shot_left = minf(_shot_left, 0.15)
		_combo_left = 0.0
		_volley = 0
		queue_redraw()
		_spin = 0.0
	weapons[slot] = weapon_id
	weapon = Data.weapon(weapon_id)
	weapon["energy"] = cost_of(weapon_id)
	if weapon_id == Data.heroes[id]["weapon"]:
		weapon["slash_energy"] = 0.0
	_gun.texture = SpriteLibrary.frame(weapon_id)
	if _sprite.material:
		(_sprite.material as ShaderMaterial).set_shader_parameter("rim", glow_colour())


## The colour of the aura: the element in hand, or a pale blue.
func glow_colour() -> Color:
	return Reactions.ELEMENT_COLORS.get(weapon.get("element", ""), Rim.HERO)


## Seconds before the weapon of a slot can attack again.
func wait_of(which: int) -> float:
	return maxf(_shot_left if which == slot else float(waits[which]), 0.0)


## Energy per attack. A hero's own starting weapon never runs dry in their hands.
func cost_of(weapon_id: String) -> float:
	return 0.0 if weapon_id == Data.heroes[id]["weapon"] else float(Data.weapon(weapon_id)["energy"])


## What the key and the card show: the cost of one attack, with what it throws.
func price(weapon_id: String) -> float:
	var slash: float = 0.0 if weapon_id == Data.heroes[id]["weapon"] else float(Data.weapon(weapon_id)["slash_energy"])
	return cost_of(weapon_id) + slash


## Pays for what a blade throws; without the energy it still cuts.
func pay_slash() -> bool:
	var cost: float = weapon["slash_energy"] * energy_scale
	if energy < cost:
		return false
	energy -= cost
	return true


## A step or a leap of an attack; "safe" seconds of it cannot be hurt.
func leap(offset: Vector2, safe := 0.0) -> void:
	move_and_collide(offset)
	_hurt_left = maxf(_hurt_left, safe)


## A step of an attack that is seen being taken, not a jump.
func glide(offset: Vector2, time: float) -> void:
	_glide = offset / time
	_glide_left = time


## Takes a new weapon into the empty slot, or instead of the one in the hands.
## Returns the weapon that has to go to the floor, "" when there is none.
func give(weapon_id: String) -> String:
	var dropped := ""
	if weapons[1 - slot] == "":
		waits[slot] = maxf(_shot_left, 0.0)
		slot = 1 - slot
	else:
		dropped = weapons[slot]
	levels[slot] = 0
	equip(weapon_id)
	return dropped


## Both weapons become the one given, in the first slot.
func fuse(weapon_id: String) -> void:
	slot = 0
	weapons[1] = ""
	levels[0] = 0
	levels[1] = 0
	equip(weapon_id)


## Changes hands; false while there is only one weapon.
func switch_weapon() -> bool:
	if weapons[1 - slot] == "" or not is_alive():
		return false
	# Changing hands does not skip a reload.
	waits[slot] = 1.0 / weapon["rate"] if _volley > 0 else maxf(_shot_left, 0.0)
	_volley = 0
	slot = 1 - slot
	_rested = float(waits[slot]) <= 0.0
	var wait := maxf(waits[slot], 0.15)
	equip(weapons[slot])
	# A weapon that paints circles opens on its own; after that it waits for the button.
	_opening = weapon["kind"] == "zone" or weapon.get("cast", "") in CIRCLES
	_shot_left = wait
	Sound.play("pickup")
	return true


## The strike a circle weapon makes by itself the moment it is taken up, so that
## even the quickest swap there and back gets it. False when there is nothing to
## hit, no energy for it, or the weapon is still resting.
func take_opening() -> bool:
	if not (_opening and _rested and _opens_on(target)) or energy < weapon["energy"] * energy_scale:
		return false
	_opening = false
	_shot_left = OPENING_REST / (weapon["rate"] * (1.0 + rate_bonus))
	return true


## Pays the energy of one attack; false when there is not enough for it.
func pay_shot() -> bool:
	if energy < weapon["energy"] * energy_scale:
		return false
	energy -= weapon["energy"] * energy_scale
	return true


## A blow with the butt of the weapon, for when the energy is gone.
func shove() -> void:
	_volley = 0
	_shot_left = SHOVE_TIME
	attack_pose(true)


## Attacks a second of a weapon row, with volleys counted in.
static func per_second(row: Dictionary) -> float:
	var volley: Array = VOLLEYS.get(row["template"], [1, 0.0])
	return volley[0] / (volley[1] * (volley[0] - 1) + 1.0 / row["rate"])


## Puts on a passive item from data/items.csv.
func wear(item_id: String) -> void:
	var item: Dictionary = Data.items[item_id]
	var value: float = item["value"]
	items.append(item_id)
	match item["effect"]:
		"armor": armor += value
		"hp":
			max_hp += value
			heal(value)
		"speed": speed *= 1.0 + value
		"greed": greed += value
		"damage": power += value
		"rate": rate_bonus += value
		"crit": crit += value
		"lifesteal": lifesteal += value
		"cooldown": cooldown_cut = minf(cooldown_cut + value, 0.6)
		"energy": max_energy += value
		"energy_regen": energy_regen += value
		"regen": regen += value
		"magnet": magnet += value
		"block": block_time = value if block_time <= 0 else minf(block_time, value)


func boost(speed_part: float, power_part: float, time: float) -> void:
	_speed_boost = speed_part
	_power_boost = power_part
	_boost_left = time


func blinded() -> bool:
	return _blind_left > 0


func blind() -> void:
	_blind_left = 1.5


## A short one-off animation that walking does not interrupt.
func _pose(animation: StringName, time: float) -> void:
	_pose_left = time
	_sprite.play(animation)


func attack_pose(melee: bool) -> void:
	if _pose_left <= 0 and _dodge_left <= 0 and _cast_left <= 0:
		_pose(&"attack" if melee else &"shoot", 0.15)


## The picture above the head for the strongest effect on the hero.
func _update_aura() -> void:
	var sprite := ""
	if not Meta.setting("glow") or int(Meta.setting("quality")) == 0:
		sprite = ""
	elif _shield_left > 0 or aegis:
		sprite = "fx-st-shielded"
	elif _slow_left > 0:
		sprite = "fx-st-slow"
	elif _boost_left > 0:
		sprite = "fx-st-haste" if _speed_boost > 0 else "fx-st-curse"
	elif regen > 0 and hp < max_hp:
		sprite = "fx-st-regen"
	elif _blind_left > 0:
		sprite = "fx-st-blind"
	elif energy < 10:
		sprite = "fx-st-silence"
	elif greed > 0.25:
		sprite = "fx-st-charm"
	_aura.visible = sprite != ""
	if sprite != "" and _aura.get_meta(&"fx", "") != sprite:
		_aura.set_meta(&"fx", sprite)
		_aura.sprite_frames = SpriteLibrary.animations({"idle": sprite})
		_aura.play(&"idle")

## Nothing hurts the hero for this long.
func shield(time: float) -> void:
	_shield_left = maxf(_shield_left, time)


func is_alive() -> bool:
	return hp > 0


## Current damage multiplier, with the low-health talent.
func strength() -> float:
	return cheat_damage * (power + (_power_boost if _boost_left > 0 else 0.0) + (Talents.total(id, "rage") if hp < max_hp * 0.5 else 0.0))


func dodge(direction: Vector2) -> void:
	if not is_alive() or _turning > 0:
		return
	if _cooldown > 0:
		_dodge_buffer = BUFFER
		_buffer_direction = direction
		return
	_dodge_buffer = 0.0
	_dodge_direction = direction.normalized() if direction != Vector2.ZERO else aim
	_dodge_left = DODGE_TIME
	ambush_left = DODGE_TIME + AMBUSH_TIME
	_cooldown = DODGE_COOLDOWN * dash_scale * (0.65 if ability["passive"] == "nimble" else 1.0)
	_sprite.play(&"dodge")
	Sound.play("roll")
	Sound.play("jump")


## The clocks of a hero who is somewhere the hall does not run.
func cool(delta: float) -> void:
	_hurt_left -= delta
	_dodge_left -= delta
	_shield_left -= delta
	_perfect_wait -= delta
	_block_wait -= delta
	velocity = Vector2.ZERO


## Some blows are no matter of a dash: it ends, and saves nobody.
func break_dash() -> void:
	_dodge_left = -1.0


func dashing() -> bool:
	return _dodge_left > 0


## The weapon jumps back after a shot.
func recoil(pixels: float) -> void:
	_recoil = pixels


## Pays for the ability; true when it goes off.
func cast() -> bool:
	if not is_alive() or _turning > 0 or ability_wait > 0 or energy < ability["cost"]:
		return false
	energy -= ability["cost"]
	ability_wait = ability["cooldown"] * (1.0 - cooldown_cut)
	_cast_left = 0.4
	_sprite.play(&"ability")
	return true


func wear_dye(dye: Color) -> void:
	(_sprite.material as ShaderMaterial).set_shader_parameter("dye", dye)


func blink(offset: Vector2) -> void:
	move_and_collide(offset)
	_hurt_left = maxf(_hurt_left, 0.5)


## On ice for as long as this is called.
func skate() -> void:
	_icy = 0.1


## Slowed for no longer than the hero stands in it.
func mire() -> void:
	_slow_left = maxf(_slow_left, 0.1)


func slow() -> void:
	_slow_left = 1.5


## "by" names whoever struck, for the screen that says who won.
func hurt(amount: float, by := "") -> void:
	if cheat_invincible:
		return
	if is_alive() and _dodge_left > DODGE_TIME - PERFECT_WINDOW and _perfect_wait <= 0 and _hurt_left <= 0:
		_perfect_wait = PERFECT_REST
		energy = minf(energy + PERFECT_ENERGY, max_energy)
		perfected.emit()
	if not is_alive() or _dodge_left > -DODGE_GRACE or _hurt_left > 0 or _shield_left > 0:
		return
	_hurt_left = 0.6
	if Meta.setting("haptics"):
		Input.vibrate_handheld(40)
	if aegis:
		aegis = false
		Sound.play("block")
		return
	if _block_wait <= 0 and block_time > 0:
		_block_wait = block_time
		Sound.play("block")
		return
	amount *= 100.0 / (100.0 + armor)
	if ability["passive"] == "iron_will" and hp < max_hp * 0.5:
		amount *= 0.85
	if amount >= hp and hp > max_hp * LAST_CHANCE:
		amount = hp - 1.0
		_hurt_left = LAST_CHANCE_SAFE
	hp = maxf(hp - amount, 0)
	taken += amount
	if by != "":
		last_blow = by
	Sound.play("pain")
	_pose(&"hit", 0.25)
	hurt_taken.emit()
	_fall_if_spent()


## Harm that never stops while it lasts, like the edge of a closing room: neither a dash nor the
## moment of safety after a blow holds it off.
func burn(amount: float, by := "") -> void:
	if cheat_invincible or not is_alive() or _shield_left > 0:
		return
	hp = maxf(hp - amount, 0.0)
	taken += amount
	if by != "":
		last_blow = by
	_burn_wait -= amount
	if _burn_wait <= 0:
		_burn_wait = max_hp * 0.04
		Sound.play("ringburn")
		_pose(&"hit", 0.15)
		burnt.emit()
		if Meta.setting("haptics"):
			Input.vibrate_handheld(25)
	_fall_if_spent()


func _fall_if_spent() -> void:
	if hp == 0:
		_turning = 0.0
		_gun.hide()
		_sprite.modulate = Color.WHITE
		_sprite.play(&"death")
		Sound.play("herodeath")
		Sound.play("fall")
		died.emit()


func revive() -> void:
	hp = max_hp * 0.5
	_hurt_left = 2.0
	_gun.show()
	var light := Skins.effect(id, "revive")
	_pose(&"revive", 0.6 if light == "" else 1.0)
	if light != "":
		# Behind the hero, at the feet they rise on.
		var burst := AnimatedSprite2D.new()
		burst.sprite_frames = SpriteLibrary.animations({"idle": light}, ["idle"])
		burst.scale = _sprite.scale
		burst.position = _sprite.position
		burst.offset.y = 13.0 - float(SpriteLibrary.entry(light)["height"]) / 2.0
		burst.animation_finished.connect(burst.queue_free)
		add_child(burst)
		move_child(burst, 0)
		burst.play(&"idle")
	Sound.play("levelup")


func heal(amount: float, from := "other") -> void:
	var before := hp
	hp = minf(hp + amount * heal_scale, max_hp)
	healed[from] = healed.get(from, 0.0) + hp - before


## Healing earned by striking and by time; it runs dry when there is too much of it.
func drain(amount: float, from: String) -> void:
	var given := minf(amount, minf(_drain * max_hp, max_hp - hp))
	if given <= 0:
		return
	_drain -= given / max_hp
	heal(given, from)


func _open(point: Vector2) -> bool:
	return not sight.is_valid() or sight.call(position, point)


## A sideways push past a corner the hero has only just caught on.
func _slip(motion: Vector2) -> Vector2:
	var way := motion.normalized()
	if maxf(absf(way.x), absf(way.y)) < 0.9 or not test_move(transform, way * 3.0):
		return Vector2.ZERO
	for offset: float in [2.0, 4.0, 6.0]:
		for turn: float in [1.0, -1.0]:
			var side := way.orthogonal() * turn
			if not test_move(transform, side * offset) and not test_move(transform.translated(side * offset), way * 3.0):
				return side * motion.length() * 0.8
	return Vector2.ZERO


## Moves, aims at the closest enemy and returns true when the weapon should attack:
## the attack button is held and the weapon is ready.
func step(delta: float, direction: Vector2, enemies: Array, attacking := false) -> bool:
	if not is_alive():
		return false
	_cooldown -= delta
	_hurt_left -= delta
	_shot_left -= delta
	waits[1 - slot] = maxf(waits[1 - slot] - delta, 0.0)
	_dodge_left -= delta
	ambush_left -= delta
	_perfect_wait -= delta
	rush_left -= delta
	_slow_left -= delta
	_cast_left -= delta
	if _combo_left > 0 and _dodge_left <= 0:
		_combo_left -= delta
		if _combo_left <= 0:
			queue_redraw()
	_block_wait -= delta
	ability_wait -= delta
	_boost_left -= delta
	_shield_left -= delta
	energy = minf(energy + delta * energy_regen, max_energy)
	_drain = minf(_drain + DRAIN_PACE * delta, DRAIN_STORE)
	drain(regen * delta, "regen")
	_dodge_buffer -= delta
	if _dodge_buffer > 0 and _cooldown <= 0:
		dodge(direction if direction != Vector2.ZERO else _buffer_direction)
	var pace := speed * cheat_speed * (0.55 if _slow_left > 0 else 1.0) * (1.0 + (_speed_boost if _boost_left > 0 else 0.0))
	velocity = _dodge_direction * speed * 2.8 if _dodge_left > 0 else direction * pace * (1.2 if rush_left > 0 else 1.0)
	# On ice the feet answer late.
	_icy -= delta
	if _icy > 0 and _dodge_left <= 0:
		velocity = _slide.move_toward(velocity, speed * 2.4 * delta)
	_slide = velocity
	velocity += _slip(velocity)
	if _dodge_left <= 0:
		velocity += drag
	drag = Vector2.ZERO
	if _glide_left > 0:
		velocity += _glide * minf(_glide_left / delta, 1.0)
		_glide_left -= delta
	move_and_slide()
	_sprite.modulate = Color(1, 0.45, 0.45) if _hurt_left > 0.4 and _sprite.animation != &"revive" else Color(0.7, 0.85, 1.4) if _shield_left > 0 else Color.WHITE
	# Blinks for as long as nothing can hurt.
	if _hurt_left > 0 and _hurt_left <= 0.4 and fmod(_hurt_left, 0.16) > 0.08:
		_sprite.modulate.a = 0.35
	_recoil = move_toward(_recoil, 0.0, delta * 20.0)
	_pose_left -= delta
	if _turning > 0:
		_turning -= delta
		if _turning <= 0:
			Skins.second = true
			wear_outfit()
			_gun.visible = is_alive()
	_step_wait -= delta
	_blind_left -= delta
	if direction != Vector2.ZERO and _step_wait <= 0 and _dodge_left <= 0:
		_step_wait = 0.4
		Sound.play("step")
	if _dodge_left + delta > 0 and _dodge_left <= 0:
		Sound.play("land")
		landed.emit()
	_update_aura()
	_leave_trail(delta, direction)
	if _dodge_left <= 0 and _cast_left <= 0 and _pose_left <= 0:
		_sprite.play(&"run" if direction != Vector2.ZERO else &"idle")
	# The closest foe in the open comes first, one behind a wall only if there is no other.
	var previous: Variant = target
	target = null
	var best := 190.0
	var hidden: Node2D = null
	var hidden_best := 190.0
	# While a boss's parts are in reach they are aimed at, and the armoured boss is the last resort.
	var want: float = float(weapon["reach"]) + 25.0 if weapon["kind"] == "melee" else PART_AIM
	var part_near := enemies.any(func(e: Node2D) -> bool:
		return "boss" in e and e.is_awake() and e.hp > 0 and position.distance_to(e.position) < want and _open(e.position))
	for enemy: Node2D in enemies:
		var distance := position.distance_to(enemy.position)
		if "boss" in enemy:
			# Spread over the room, a part is picked up from further than other foes.
			distance *= 190.0 / PART_AIM
		elif part_near and enemy.is_boss and enemy.parts > 0:
			distance = 189.0
		if not enemy.is_awake():
			continue
		if sight.is_valid() and not sight.call(position, enemy.position):
			if distance < hidden_best:
				hidden_best = distance
				hidden = enemy
		elif distance < best:
			best = distance
			target = enemy
	if not target:
		target = hidden
	# The aim holds on to its foe until another is clearly closer.
	if target and is_instance_valid(previous) and previous != target and enemies.has(previous) and previous.is_awake() and previous.hp > 0:
		var held := position.distance_to(previous.position)
		if part_near and previous.is_boss:
			held = 1000.0
		if held < 190.0 and _open(previous.position) == _open(target.position) and position.distance_to(target.position) > held * 0.8:
			target = previous
	if target and Meta.setting("auto_aim"):
		# From chest to body: that is where shots fly and blades land, and what hovers is hit too.
		var line: Vector2 = target.position + Vector2(0, -target.chest) - position - Vector2(0, -6)
		if line.length() > 1.0:
			aim = line.normalized()
	elif direction != Vector2.ZERO:
		aim = direction.normalized()
	_sprite.flip_h = aim.x < 0
	_hold_gun(delta)
	var melee: bool = weapon["kind"] == "melee"
	# Only a blade can strike out of a dash.
	_spin_up(delta, attacking and _dodge_left <= 0)
	# A volley once begun is fired to its end.
	var opens := _opening and _opens_on(target)
	if not (attacking or opens or _volley > 0) or (_dodge_left > 0 and not melee) or _shot_left > 0:
		return false
	# A long-resting cast is not thrown at empty air.
	if weapon.get("cast", "") == "tornado" and not target:
		return false
	_opening = false
	var volley: Array = VOLLEYS.get(weapon["template"], [1, 0.0])
	_volley = (_volley + 1) % int(volley[0])
	if _volley > 0:
		_shot_left = volley[1]
	else:
		var turn := lerpf(SPIN_FROM, SPIN_TO, _spin) if weapon["template"] == "minigun" else 1.0
		_shot_left = 1.0 / (weapon["rate"] * turn * (1.0 + rate_bonus))
		# Nobody called for this one: it struck on its own once the foe came in reach.
		if opens and not attacking:
			_shot_left *= OPENING_REST
	_use_left = USE_TIME
	dash_strike = melee and _dodge_left > 0
	if melee and not dash_strike and weapon["combo"]:
		combo = (combo + 1) % 3 if _combo_left > 0 else 0
		_combo_left = _shot_left + COMBO_PAUSE
		if combo == 2:
			_shot_left *= FINISH_REST
		queue_redraw()
	return true


## Whether a circle would catch this foe: a ring only reaches so far from the hero.
func _opens_on(foe: Variant) -> bool:
	if not is_instance_valid(foe):
		return false
	return weapon.get("cast", "") != "ring" or position.distance_to(foe.position) <= weapon["blast"] + foe.radius


## The barrels of a minigun gather speed while the button is held and lose it twice as fast.
func _spin_up(delta: float, firing: bool) -> void:
	var spinning: bool = weapon["template"] == "minigun"
	_spin = clampf(_spin + delta / SPIN_TIME * (1.0 if firing else -2.0), 0.0, 1.0) if spinning else 0.0
	_smoke.visible = _spin >= 1.0
	_smoke.position = _gun.position + aim * 9.0


## An outfit leaves its own trace behind a run and a dash.
func _leave_trail(delta: float, direction: Vector2) -> void:
	_trail_wait -= delta
	var sprite := Skins.effect(id, "trail")
	if sprite == "" or _trail_wait > 0 or (direction == Vector2.ZERO and _dodge_left <= 0):
		return
	_trail_wait = 0.06 if _dodge_left > 0 else 0.16
	var mark := AnimatedSprite2D.new()
	mark.sprite_frames = SpriteLibrary.animations({"idle": sprite}, ["idle"])
	mark.position = position + Vector2(0, -7)
	mark.scale = _sprite.scale
	mark.flip_h = aim.x < 0
	mark.animation_finished.connect(mark.queue_free)
	add_sibling(mark)
	get_parent().move_child(mark, get_index())
	mark.play(&"idle")


## Under the feet: the charge of a mastered weapon, and three pips for the hits of a combo.
func _draw() -> void:
	if Mastery.mastered(weapon.get("template", "")):
		draw_rect(Rect2(-7, 8, 15, 2), Color("171229"))
		draw_rect(Rect2(-7, 8, 15.0 * charge / Mastery.EVERY, 2), Color("aef4ff") if charge < Mastery.EVERY else Color("ffe45e"))
	if not weapon.get("combo", false) or _combo_left <= 0:
		return
	for i in 3:
		var colour := Color("171229") if i > combo else Color("ffe45e") if combo == 2 else Color.WHITE
		draw_rect(Rect2(-6 + i * 5, 4, 3, 2), colour)
