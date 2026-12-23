extends RefCounted
## Crates that shield until they wear down and break, and barrels: a hit that
## has a direction sends a barrel rolling until it runs into something and
## blows up; anything else lights its fuse where it stands.

const Crack := preload("res://game/crack.gd")
const CRATE_HEALTH := 60.0
const CRATE_GROWTH := 0.2
const FUSE := 0.35
const BLAST := 44.0
const ROLL_SPEED := 160.0
const ROLL_REACH := 8.0
## A crate shows the next stage of damage as its health falls below these shares.
const WORN: Array[float] = [0.66, 0.33]

var run: Node
## cell -> {node, health, full, barrel, fuse, worn}
var pieces: Dictionary = {}
## Barrels on the move: {node, way}
var rolling: Array[Dictionary] = []


func clear() -> void:
	pieces.clear()
	for barrel in rolling:
		barrel["node"].queue_free()
	rolling.clear()


func place(cell: Vector2i, barrel: bool) -> void:
	var node := Sprite2D.new()
	if barrel:
		node.texture = SpriteLibrary.frame("pr-barrel-explosive")
	else:
		var looks: String = {"tech": "tech-prop-crate", "void": "tech-prop-crate", "mines": "mines-prop-crate"}.get(run.biome["id"], "crate")
		node.texture = SpriteLibrary.frame(looks)
		node.set_meta(&"looks", looks)
	node.position = (Vector2(cell) + Vector2(0.5, 1.0)) * 16
	node.offset = Vector2(0, -8)
	run._world.add_child(node)
	run._room.block(cell)
	var full: float = 1.0 if barrel else CRATE_HEALTH * (1.0 + CRATE_GROWTH * (run.floor_number - 1))
	pieces[cell] = {"node": node, "health": full, "full": full, "barrel": barrel, "fuse": -1.0, "worn": 0}


## A weak spot in a wall: it takes a couple of blows and hides something.
func crack(cell: Vector2i) -> void:
	var node := Crack.new()
	node.position = (Vector2(cell) + Vector2(0.5, 1.0)) * 16
	node.z_index = 1
	run._world.add_child(node)
	pieces[cell] = {"node": node, "health": 2.0, "full": 2.0, "barrel": false, "fuse": -1.0, "worn": 0, "crack": true}


## A hit on whatever stands at a point; false when nothing does.
func hit(point: Vector2, damage: float, push := Vector2.ZERO) -> bool:
	var cell := Vector2i((point / 16).floor())
	if not pieces.has(cell):
		return false
	_damage(cell, damage, push)
	return true


## Hits everything within a radius: blasts of weapons and barrels.
func hit_area(centre: Vector2, reach: float, damage: float) -> void:
	for cell: Vector2i in pieces.keys():
		if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(centre / 16) * 16 <= reach:
			_damage(cell, damage)


## A melee swing.
func swing(from: Vector2, aim: Vector2, reach: float, half: float, damage: float) -> void:
	for cell: Vector2i in pieces.keys():
		var offset: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * 16 - from
		if offset.length() <= reach + 8 and absf(aim.angle_to(offset)) <= half:
			_damage(cell, damage, aim)


func _damage(cell: Vector2i, damage: float, push := Vector2.ZERO) -> void:
	if not pieces.has(cell):
		return
	var piece: Dictionary = pieces[cell]
	if piece.has("crack"):
		# Counted in blows, not in damage, so that no weapon goes straight through.
		piece["health"] -= 1.0
		var spot: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * 16
		run.effect("dec-fx-spark", spot)
		piece["node"].worn = true
		Sound.play("block")
		if piece["health"] <= 0:
			piece["node"].queue_free()
			pieces.erase(cell)
			run.finds.secret(spot)
		return
	if piece["barrel"]:
		if piece["fuse"] < 0 and not _roll(cell, push):
			piece["fuse"] = FUSE
			Sound.play("click")
		return
	piece["health"] -= damage
	run.effect("dec-fx-spark", piece["node"].position + Vector2(0, -8))
	if piece["health"] > 0:
		_wear(piece)
		return
	var where: Vector2 = piece["node"].position + Vector2(0, -8)
	_remove(cell)
	run.effect("fx-cover-debris", where)
	run.effect("fx-dust", where)
	Sound.play("kill")
	run._lay("dec-deb-wood", where)
	var roll: float = run.random.randf()
	if roll < 0.18 and not run.fighting():
		run.loot.drop("it-coin-copper", where, 1 + run.floor_number)
	elif roll < 0.3:
		run.loot.drop("it-orb-blue", where)


## A worn crate shows more cracks and sheds splinters, and shudders when struck.
func _wear(piece: Dictionary) -> void:
	var node: Sprite2D = piece["node"]
	var share: float = piece["health"] / piece["full"]
	while piece["worn"] < WORN.size() and share <= WORN[piece["worn"]]:
		piece["worn"] += 1
		node.texture = SpriteLibrary.frame("%s-dmg%d" % [node.get_meta(&"looks"), piece["worn"]])
		run.effect("dec-deb-plank", node.position + Vector2(0, -6))
	var tween := node.create_tween()
	tween.tween_property(node, "offset:x", 1.5, 0.03)
	tween.tween_property(node, "offset:x", -1.0, 0.04)
	tween.tween_property(node, "offset:x", 0.0, 0.04)


## Sends a barrel on its way; false when something stands right in front of it.
func _roll(cell: Vector2i, push: Vector2) -> bool:
	if push == Vector2.ZERO:
		return false
	var way := push.normalized()
	var from := (Vector2(cell) + Vector2(0.5, 0.5)) * 16
	# Twelve pixels along any direction is already outside the barrel's own cell.
	if _stops(from + way * 12.0):
		return false
	_remove(cell)
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": "pr-barrel-explosive-roll"})
	node.position = from
	node.flip_h = way.x < 0
	run._world.add_child(node)
	node.play(&"idle")
	rolling.append({"node": node, "way": way, "gone": 0.0})
	Sound.play("block")
	return true


func _stops(point: Vector2) -> bool:
	return run._room.blocked(point) or not run._room.inner().grow(-4).has_point(point)


func _step_rolling(delta: float) -> void:
	for barrel in rolling.duplicate():
		if not rolling.has(barrel):
			continue
		var node: Node2D = barrel["node"]
		var next: Vector2 = node.position + barrel["way"] * ROLL_SPEED * delta
		var met: bool = _stops(next + barrel["way"] * 6.0) or run.enemies().any(func(enemy: Node2D) -> bool:
			return enemy.is_awake() and enemy.hp > 0 and enemy.position.distance_to(next) <= enemy.radius + ROLL_REACH)
		# A barrel sent back by a foe's shot does not roll through the hero either.
		met = met or (barrel["gone"] > 20 and run.hero().position.distance_to(next) <= ROLL_REACH)
		if not met:
			barrel["gone"] += ROLL_SPEED * delta
			node.position = next
			continue
		rolling.erase(barrel)
		node.queue_free()
		_blow(next)


func step(delta: float) -> void:
	_step_rolling(delta)
	for cell: Vector2i in pieces.keys():
		if not pieces.has(cell):
			continue
		var piece: Dictionary = pieces[cell]
		if piece["fuse"] < 0:
			continue
		piece["fuse"] -= delta
		piece["node"].modulate = Color(3, 2, 1.5) if fmod(piece["fuse"], 0.12) > 0.06 else Color.WHITE
		if piece["fuse"] <= 0:
			_explode(cell)


func _explode(cell: Vector2i) -> void:
	_remove(cell)
	_blow((Vector2(cell) + Vector2(0.5, 0.5)) * 16)


func _blow(centre: Vector2) -> void:
	Sound.play("explosion")
	run.effect("fx-explosion", centre)
	run.effect("fx-expl-48", centre)
	run.effect("fx-smoke2", centre)
	run._lay("dec-st-scorch", centre)
	run.screen_fx.flash("fx-flash-white")
	run.feel.stop(0.07)
	run.feel.shake(0.25, 3.0)
	# It hurts both sides: the foes a lot, a hero who stands too close a little.
	var damage: float = 30.0 + 12.0 * run.floor_number
	for enemy: Node2D in run.enemies():
		if enemy.is_awake() and enemy.position.distance_to(centre) <= BLAST + enemy.radius:
			run.combat.strike(enemy, damage, centre.direction_to(enemy.position), "burn", 0.5, "fire", false, false)
	if run.hero().position.distance_to(centre) <= BLAST - 8:
		run.hero().hurt(10.0 + 3.0 * run.floor_number, "An exploding barrel")
	hit_area(centre, BLAST, 100000.0)


func _remove(cell: Vector2i) -> void:
	pieces[cell]["node"].queue_free()
	pieces.erase(cell)
	run._room.unblock(cell)
	run.cells[run.at].get_or_add("cleared_cover", {})[cell] = true
