extends SceneTree
## godot --headless -s tests/coverage.gd : how much of the pack the game already uses.
## A sprite counts when its id is written in a table, a screen or a script.

const SOURCES := ["res://data", "res://ui", "res://game", "res://autoload", "res://scripts", "res://scenes"]


func _init() -> void:
	var words := {}
	var pattern := RegEx.create_from_string("[a-z0-9][a-z0-9-]*[a-z0-9]")
	var text := ""
	for folder in SOURCES:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() in ["gd", "csv", "json", "tscn"]:
				text += FileAccess.get_file_as_string(folder + "/" + file) + "\n"
	for found in pattern.search_all(text):
		words[found.get_string()] = true
	# Ids that the code builds from a pattern.
	for hero: String in load("res://autoload/data.gd").load_table("heroes"):
		for animation in ["idle", "run", "dodge", "death", "ability"]:
			words["hero-%s-%s" % [hero, animation]] = true
	for kind in ["wood", "iron", "gold", "cursed", "tech"]:
		words["room-chest-%s-idle" % kind] = true
		words["room-chest-%s-open" % kind] = true
	for kind in ["wood", "iron", "stone", "boss", "magic", "vault"]:
		for state in ["closed", "open", "opened"]:
			words["room-door-%s-%s" % [kind, state]] = true
	for kind in ["cave", "ice", "lava", "swamp", "desert"]:
		for state in ["closed", "open", "opened"]:
			words["room-bdoor-%s-%s" % [kind, state]] = true
	for kind in ["heal", "curse", "gamble"]:
		words["room-shrine-%s-idle" % kind] = true
		words["room-shrine-%s-use" % kind] = true
	for spirit in ["oracle", "phoenix", "cat", "tree", "seraph", "orb"]:
		words["por-myst-" + spirit] = true
		words["sanc-floor-" + spirit] = true
		words["sanc-aura-" + spirit] = true
	for spirit in ["oracle", "phoenix", "cat", "tree", "oph", "orb"]:
		for state in ["idle", "act", "appear"]:
			words["npc-%s-%s" % [spirit, state]] = true
	for glyph in ["eye", "star", "spiral", "moon", "flame", "leaf"]:
		words["sanc-glyph-" + glyph] = true
	for i in 3:
		words["room-exit-%d" % (i + 1)] = true
	for kind in ["slime", "poison", "acid", "blood", "lava", "oil", "ice", "arcane", "water"]:
		words["dec-pud-" + kind] = true
	for kind in ["bone", "crystal", "metal", "stone", "wood"]:
		words["dec-deb-" + kind] = true
	for status in ["armor", "regen", "strength", "crit", "lucky", "vampire", "haste", "time", "shield", "bless", "rage", "reflect"]:
		words["icon-st-" + status] = true
	for status: String in load("res://autoload/data.gd").load_table("statuses"):
		words["icon-st-" + status] = true
	for biome: String in load("res://autoload/data.gd").load_table("biomes"):
		words["por-boss-" + biome] = true
	for hero: String in load("res://autoload/data.gd").load_table("heroes"):
		words["por-hero-" + hero] = true
		for animation in ["attack", "shoot", "hit", "revive"]:
			words["hero-%s-%s" % [hero, animation]] = true
	for kind in ["wood", "iron", "gold", "magic", "cursed"]:
		words["it-chest-" + kind] = true
		words["it-chest-%s-open" % kind] = true
	for liquid in ["water", "lava", "bog", "neon"]:
		words["shared-liquid-" + liquid] = true
	for part in ["plasmabolt", "railshot"]:
		words["fx-" + part] = true
	for npc in ["merchant", "smith", "alch", "captive"]:
		words["npc-%s-act" % npc] = true
	# Shots burst with the "-hit" picture that matches their "-fly" one.
	for word: String in words.keys():
		if word.begins_with("proj-") and word.ends_with("-fly"):
			words[word.trim_suffix("-fly") + "-hit"] = true
	for i in 4:
		words["pr-portal-%d" % (i + 1)] = true
	for biome: String in load("res://autoload/data.gd").load_table("biomes"):
		for part in ["shore", "bridge", "top", "stairs"]:
			words["%s-%s" % [biome, part]] = true
		for layer in ["far", "mid", "near"]:
			words["bg-%s-%s" % [biome, layer]] = true
	var used := 0
	var total := 0
	for file in DirAccess.get_files_at("res://assets/atlas"):
		if not file.ends_with(".json") or not file[0].is_valid_int():
			continue
		var atlas := file.get_basename()
		var count := 0
		var entries: Array = SpriteLibrary.entries(atlas)
		if "--list" in OS.get_cmdline_user_args() and not atlas.begins_with("20") and not atlas.begins_with("15"):
			print("MISSING ", atlas, " ", " ".join(entries.filter(func(e: Dictionary) -> bool: return not words.get(e["id"], false)).map(func(e: Dictionary) -> String: return e["id"])))
		for entry: Dictionary in entries:
			if words.get(entry["id"], false):
				count += 1
		print("%-24s %4d / %d" % [atlas, count, entries.size()])
		used += count
		total += entries.size()
	print("used %d of %d sprites (%.1f%%)" % [used, total, 100.0 * used / total])
	quit()
