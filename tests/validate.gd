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
	# A table Godot takes for translations is left out of the APK and is missing only there.
	for file: String in DirAccess.get_files_at("res://data"):
		if file.ends_with(".csv"):
			_check(FileAccess.get_file_as_string("res://data/%s.import" % file).contains('importer="keep"'), "%s: not kept as a raw file, the APK will lack it" % file)
	var statuses: Dictionary = data.load_table("statuses")
	var casts: Dictionary = data.load_table("casts")
	for id: String in weapons:
		_check(weapons[id]["cast"] == "" or casts.has(weapons[id]["cast"]), "weapon %s: unknown cast" % id)
		_check((weapons[id]["cast"] == "tornado") == false or weapons[id]["element"] == "air", "weapon %s: only air weapons call a tornado" % id)
	for id: String in casts:
		_sprite(casts[id]["projectile"])
		_check(casts[id]["title"] != "" and casts[id]["does"] != "", "cast %s: no words" % id)
		_check(casts[id]["kind"] in ["shot", "bounce", "beam", "chain", "zone", "meteor", "strike", "spikes", "wave", "rain", "ring", "burst", "pulsar", "satellites", "tornado"], "cast %s: unknown kind" % id)
	for id: String in templates:
		_sprite(templates[id]["projectile"])
		_check(templates[id]["kind"] in ["shot", "boomerang", "melee", "beam", "chain", "zone", "sonic"], "template %s: unknown kind" % id)
		_check(templates[id]["title"] != "" and templates[id]["does"] != "", "template %s: no words" % id)
		_check(float(templates[id]["knock"]) >= 0 and float(templates[id]["knock"]) <= 10, "template %s: knockback out of range" % id)
		_check(templates[id]["status"] == "" or statuses.has(templates[id]["status"]), "template %s: unknown status" % id)
	for id: String in weapons:
		_check(weapons[id]["status"] == "" or statuses.has(weapons[id]["status"]), "weapon %s: unknown status" % id)
	for id: String in statuses:
		_sprite(statuses[id]["fx"])
		# A boss shows its ailments over the screen: every one needs a picture.
		_sprite(SpriteLibrary.status_icon(id))
	var biomes: Dictionary = data.load_table("biomes")
	for id: String in data.load_table("items"):
		_sprite(id)
	var sounds: Dictionary = data.load_table("sounds")
	for id: String in sounds:
		_check(ResourceLoader.exists(sounds[id]["file"]), "sound %s: no file" % id)
	for row: Dictionary in data.load_table("traps").values():
		_sprite(row["id"])
		_check(sounds.has(row["sound"]), "trap %s: unknown sound" % row["id"])
		for biome in row["biomes"].split("|"):
			_check(biomes.has(biome), "trap %s: unknown biome" % row["id"])
	for row: Dictionary in data.load_table("elements").values():
		for column in ["hit", "proj", "nova", "glyph"]:
			_sprite(row[column])
	for row: Dictionary in data.load_table("templates").values():
		_check(sounds.has(row["sound"]), "template %s: unknown sound" % row["id"])
	var roles := {}
	for row: Dictionary in data.load_table("props").values():
		_sprite(row["id"])
		roles[row["role"]] = true
	for role in ["break", "light", "decor", "start", "stairs", "merchant", "smith", "alchemist", "oracle", "mystic", "chest", "captive", "secret"]:
		_check(roles.has(role), "props: no " + role)
	var bosses: Dictionary = data.load_table("bosses")
	for id: String in bosses:
		var boss: Dictionary = bosses[id]
		for column in ["idle", "move", "attack", "shoot", "death", "roar", "rage_idle", "rage_move", "rage_attack", "ult", "projectile", "ult_projectile"]:
			if boss[column] != "":
				_sprite(boss[column])
		_check(biomes.has(boss["biome"]), "boss %s: unknown biome" % id)
		_check(enemies.has(boss["helper"]), "boss %s: unknown helper" % id)
	for id: String in biomes:
		for column in ["floor", "variants", "accent", "rune", "walls", "torch", "closed", "open", "props", "unique", "decals", "hang", "liquid", "weather"]:
			for sprite in String(biomes[id][column]).split("|", false):
				if sprite != "shared":
					_sprite(sprite)
		for layer in ["far", "mid", "near"]:
			_sprite("bg-%s-%s" % [id, layer])
		for kind in ["mini", "boss"]:
			_check(bosses.values().any(func(row: Dictionary) -> bool: return row["biome"] == id and row["kind"] == kind), "biome %s: no %s" % [id, kind])
		_check(enemies.values().any(func(row: Dictionary) -> bool: return row["biome"] == id and row["cost"] <= 2), "biome %s: no cheap enemy" % id)
	var abilities: Dictionary = data.load_table("abilities")
	for id: String in heroes:
		_check(abilities.has(id), "hero %s: no ability" % id)
		_sprite("hero-%s-ability" % id)
	for id: String in enemies:
		_sprite(id)
		var enemy: Dictionary = enemies[id]
		if enemy["remains"] != "":
			_sprite(enemy["remains"])
		for strip in ["windup", "hit", "death"]:
			_sprite("%s-%s" % [id.trim_suffix("-idle"), strip])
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
