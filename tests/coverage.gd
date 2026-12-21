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
	for kind in ["wood", "iron", "gold", "magic", "cursed"]:
		words["it-chest-" + kind] = true
		words["it-chest-%s-open" % kind] = true
	for i in 4:
		words["pr-portal-%d" % (i + 1)] = true
	for biome: String in load("res://autoload/data.gd").load_table("biomes"):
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
		for entry: Dictionary in entries:
			if words.get(entry["id"], false):
				count += 1
		print("%-24s %4d / %d" % [atlas, count, entries.size()])
		used += count
		total += entries.size()
	print("used %d of %d sprites (%.1f%%)" % [used, total, 100.0 * used / total])
	quit()
