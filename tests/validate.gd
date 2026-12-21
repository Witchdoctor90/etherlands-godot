extends SceneTree
## godot --headless -s tests/validate.gd : every row must point at real sprites and tables.

var _errors := 0


func _init() -> void:
	var data: GDScript = load("res://autoload/data.gd")
	var heroes: Dictionary = data.load_table("heroes")
	var weapons: Dictionary = data.load_table("weapons")
	var templates: Dictionary = data.load_table("templates")
	var rarities: Dictionary = data.load_table("rarities")
	var enemies: Dictionary = data.load_table("enemies")
	for id: String in heroes:
		for animation in ["idle", "run", "dodge", "death"]:
			_sprite("hero-%s-%s" % [id, animation])
		_check(weapons.has(heroes[id]["weapon"]), "hero %s: unknown weapon" % id)
	for id: String in weapons:
		_sprite(id)
		_check(templates.has(weapons[id]["template"]), "weapon %s: unknown template" % id)
		_check(rarities.has(weapons[id]["rarity"]), "weapon %s: unknown rarity" % id)
	var statuses: Dictionary = data.load_table("statuses")
	for id: String in templates:
		_sprite(templates[id]["projectile"])
		_check(templates[id]["kind"] in ["shot", "boomerang", "melee", "beam", "chain", "zone"], "template %s: unknown kind" % id)
		_check(templates[id]["status"] == "" or statuses.has(templates[id]["status"]), "template %s: unknown status" % id)
	for id: String in weapons:
		_check(weapons[id]["status"] == "" or statuses.has(weapons[id]["status"]), "weapon %s: unknown status" % id)
	for id: String in statuses:
		_sprite(statuses[id]["fx"])
	for id: String in data.load_table("bosses"):
		var boss: Dictionary = data.load_table("bosses")[id]
		for column in ["idle", "move", "attack", "projectile"]:
			_sprite(boss[column])
	var abilities: Dictionary = data.load_table("abilities")
	for id: String in heroes:
		_check(abilities.has(id), "hero %s: no ability" % id)
		_sprite("hero-%s-ability" % id)
	for id: String in enemies:
		_sprite(id)
		var enemy: Dictionary = enemies[id]
		_check(enemy["behaviour"] in ["chase", "orbit", "charge", "shoot", "turret", "slam", "explode", "summon"], "enemy %s: unknown behaviour" % id)
		if enemy["projectile"] != "":
			_sprite(enemy["projectile"])
		_check(enemy["extra"] == "" or enemies.has(enemy["extra"]), "enemy %s: unknown summon" % id)
	_check(data.load_table("floors").size() == 5, "floors table must have 5 rows")
	for id: String in SpriteLibrary.ids():
		var path := SpriteLibrary.texture_path(SpriteLibrary.entry(id))
		_check(ResourceLoader.exists(path), "sprite %s: missing file" % id)
	print("%d sprites, %d heroes, %d weapons, %d enemies, %d errors" % [SpriteLibrary.ids().size(), heroes.size(), weapons.size(), enemies.size(), _errors])
	quit(1 if _errors else 0)


func _sprite(id: String) -> void:
	_check(SpriteLibrary.has(id), "no sprite " + id)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr(message)
