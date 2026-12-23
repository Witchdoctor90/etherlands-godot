extends RefCounted
## What a room promises and what it hides: the sign over a door, locked caches,
## cracked walls and chests that bite.

const Meta := preload("res://game/meta.gd")
const Enemy := preload("res://game/enemy.gd")
const Difficulty := preload("res://game/difficulty.gd")
const CACHE_SPOT := Vector2(56, -40)
const MIMIC_CHANCE := 0.25
const PRIZE_WORDS := {"weapon": "A weapon", "health": "Healing", "coins": "Gold", "risk": "Danger, and riches", "boon": "A power"}

var run: Node


## The sign by every door that leads to a fight not yet won.
func signs() -> void:
	for direction: Vector2i in run._room.doors:
		var next: Dictionary = run.cells[run.at + direction]
		var prize: String = next.get("prize", "")
		if prize == "" or next["cleared"]:
			continue
		var icon := Sprite2D.new()
		icon.texture = SpriteLibrary.frame("ic-door-" + prize)
		var room_size: Vector2 = run._room.SIZE
		icon.position = room_size / 2 + Vector2(direction) * (room_size / 2 - Vector2(22, 36 if direction == Vector2i.UP else 22))
		if direction.y == 0:
			icon.position.y -= 26
		icon.z_index = 6
		run._world.add_child(icon)
		var bob := icon.create_tween().set_loops()
		bob.tween_property(icon, "offset:y", -2.0, 0.6).set_trans(Tween.TRANS_SINE)
		bob.tween_property(icon, "offset:y", 1.0, 0.6).set_trans(Tween.TRANS_SINE)


## Adds what the room promised to the chest at the end of its fight.
func promise(info: Dictionary, reward: Dictionary) -> void:
	var loot: RefCounted = run.loot
	match info.get("prize", ""):
		"weapon":
			reward["weapon"] = loot.roll_weapon(run.floor_number, run.hero().weapons, "rare")
		"health":
			reward["items"].append_array([loot.pick(["potion"]), loot.pick(["food"]), loot.pick(["food"])])
		"coins":
			reward["coins"] += 24.0 + 8.0 * run.floor_number
		"risk":
			reward["weapon"] = loot.roll_weapon(run.floor_number, run.hero().weapons, "epic")
			reward["items"].append_array([loot.pick(["gem"]), loot.pick(["gem"])])
		"boon":
			run.elite_boon = true
			run._boon_asked = false
	if info.get("key", false):
		reward["items"].append("it-key-bronze")


## The locked chest of a room and its crack in a wall; both are remembered once opened.
func furnish(info: Dictionary, seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var room: Node2D = run._room
	if info.get("cache", false) and not info.get("cache_open", false):
		var spot: Vector2 = room.free_near(Vector2(room.SIZE.x - CACHE_SPOT.x, room.SIZE.y / 2 + CACHE_SPOT.y))
		run._chests.append([run._sprite("it-chest-magic", spot), "magic", "locked"])
	if info.get("crack", false) and not info.get("crack_open", false):
		run.cover.crack(_crack_cell(dice))


## A cell of a wall without a door, the upper one for preference: it shows its face.
func _crack_cell(dice: RandomNumberGenerator) -> Vector2i:
	var room: Node2D = run._room
	var columns := int(room.SIZE.x) / 16
	var rows := int(room.SIZE.y) / 16
	for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		if side in room.doors:
			continue
		match side:
			Vector2i.UP:
				return Vector2i(dice.randi_range(5, columns - 6), 0)
			Vector2i.LEFT:
				return Vector2i(0, dice.randi_range(6, rows - 5))
			Vector2i.RIGHT:
				return Vector2i(columns - 1, dice.randi_range(6, rows - 5))
		return Vector2i(dice.randi_range(5, columns - 6), rows - 1)
	# Doors on all four sides: beside the upper one.
	return Vector2i(4, 0)


## The wall gave way: what was behind it spills into the room.
func secret(at: Vector2) -> void:
	var room: Node2D = run._room
	var inside: Vector2 = room.free_near(at.clamp(room.inner().position + Vector2(10, 10), room.inner().end - Vector2(10, 10)))
	run.cells[run.at]["crack_open"] = true
	run.effect("fx-cover-debris", at)
	run.effect("fx-dust", inside)
	run.feel.shake(0.2, 2.5)
	Sound.play("rockfall")
	run.toast("A hidden hoard!")
	var loot: RefCounted = run.loot
	for id: String in [loot.pick(["gem"]), loot.pick(["gem"]), loot.pick(["coin"]), loot.pick(["potion"])]:
		loot.drop(id, inside)
	if run.random.randf() < 0.35:
		loot.drop_weapon(loot.roll_weapon(run.floor_number, run.hero().weapons, "rare"), inside + Vector2(0, 18))


## True when the chest was locked, whether or not a key could open it.
func unlock(entry: Array) -> bool:
	if entry.size() < 3:
		return false
	if run.keys <= 0:
		run.toast("Locked: it takes a key")
		Sound.play("block")
		return true
	run.keys -= 1
	var chest: AnimatedSprite2D = entry[0]
	Meta.count("chests")
	run.feedback("fb-sparkle")
	run._chests.erase(entry)
	run.cells[run.at]["cache_open"] = true
	Sound.play("chest")
	chest.sprite_frames = SpriteLibrary.animations({"idle": "it-chest-magic-open"}, ["idle"])
	chest.play(&"idle")
	var loot: RefCounted = run.loot
	loot.drop_weapon(loot.roll_weapon(run.floor_number + 1, run.hero().weapons, "rare"), chest.position + Vector2(-26, 14))
	loot.drop(loot.roll_passive(run.floor_number + 1), chest.position + Vector2(-20, -6))
	for i in 2:
		loot.drop(loot.pick(["gem"]), chest.position + Vector2(-20, 4))
	return true


## Some small chests are alive. The roll is the room's, so loading a run does not change it.
func bites(info: Dictionary, chest: AnimatedSprite2D) -> bool:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([run.random.seed, run.floor_number, run.stage, run.at, "mimic"])
	if dice.randf() >= MIMIC_CHANCE:
		return false
	info["small_chest_open"] = true
	var row: Dictionary = Data.floors[str(run.floor_number)]
	var enemy: Node2D = Enemy.new()
	enemy.setup("hoard-mimic" if run.biome["id"] == "hoard" else "mimic", row["hp"] * Difficulty.health(run.difficulty), row["dmg"] * Difficulty.damage(run.difficulty))
	enemy.position = chest.position
	enemy.set_meta(&"mimic", true)
	chest.queue_free()
	run._add_enemy(enemy)
	run.effect("fx-poof", enemy.position)
	run.toast("A mimic!")
	Sound.play("curse")
	return true


## What a beaten mimic had swallowed.
func spit(at: Vector2) -> void:
	var loot: RefCounted = run.loot
	loot.drop_weapon(loot.roll_weapon(run.floor_number + 1, run.hero().weapons, "rare"), at)
	for i in 3:
		loot.drop(loot.pick(["gem"] if i < 2 else ["potion"]), at)
