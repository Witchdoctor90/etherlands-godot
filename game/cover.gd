extends RefCounted
## Crates that shield until they break, and barrels that blow up when hit.

const BARREL := preload("res://assets/extra/barrel-explosive.png")
const CRATE_HEALTH := 40.0
const FUSE := 0.35
const BLAST := 44.0

var run: Node
## cell -> {node, health, barrel, fuse}
var pieces: Dictionary = {}


func clear() -> void:
	pieces.clear()


func place(cell: Vector2i, barrel: bool) -> void:
	var node := Sprite2D.new()
	if barrel:
		node.texture = BARREL
	else:
		var looks: String = {"tech": "tech-prop-crate", "void": "tech-prop-crate", "mines": "mines-prop-crate"}.get(run.biome["id"], "crate")
		node.texture = SpriteLibrary.frame(looks)
	node.position = (Vector2(cell) + Vector2(0.5, 1.0)) * 16
	node.offset = Vector2(0, -8)
	run._world.add_child(node)
	run._room.block(cell)
	pieces[cell] = {"node": node, "health": 1.0 if barrel else CRATE_HEALTH, "barrel": barrel, "fuse": -1.0}


## A hit on whatever stands at a point; false when nothing does.
func hit(point: Vector2, damage: float) -> bool:
	var cell := Vector2i((point / 16).floor())
	if not pieces.has(cell):
		return false
	_damage(cell, damage)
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
			_damage(cell, damage)


func _damage(cell: Vector2i, damage: float) -> void:
	if not pieces.has(cell):
		return
	var piece: Dictionary = pieces[cell]
	if piece["barrel"]:
		if piece["fuse"] < 0:
			piece["fuse"] = FUSE
			Sound.play("click")
		return
	piece["health"] -= damage
	run.effect("dec-fx-spark", piece["node"].position + Vector2(0, -8))
	if piece["health"] > 0:
		return
	var where: Vector2 = piece["node"].position + Vector2(0, -8)
	_remove(cell)
	run.effect("fx-poof", where)
	run.effect("fx-dust", where)
	Sound.play("kill")
	run._lay("dec-deb-wood", where)
	var roll: float = run.random.randf()
	if roll < 0.18 and not run.fighting():
		run.loot.drop("it-coin-copper", where, 1 + run.floor_number)
	elif roll < 0.3:
		run.loot.drop("it-orb-blue", where)


func step(delta: float) -> void:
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
	var centre := (Vector2(cell) + Vector2(0.5, 0.5)) * 16
	_remove(cell)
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
			run.combat.strike(enemy, damage, centre.direction_to(enemy.position), "burn", 0.5, "fire")
	if run.hero().position.distance_to(centre) <= BLAST - 8:
		run.hero().hurt(10.0 + 3.0 * run.floor_number)
	hit_area(centre, BLAST, CRATE_HEALTH)


func _remove(cell: Vector2i) -> void:
	pieces[cell]["node"].queue_free()
	pieces.erase(cell)
	run._room.unblock(cell)
	run.cells[run.at].get_or_add("cleared_cover", {})[cell] = true
