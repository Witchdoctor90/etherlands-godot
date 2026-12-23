extends Node
## Game content tables (data/*.csv), keyed by the first column.

const Perks := preload("res://game/perks.gd")

var heroes: Dictionary
var weapons: Dictionary
var templates: Dictionary
var casts: Dictionary
var slashes: Dictionary
var melee: Dictionary
var rarities: Dictionary
var enemies: Dictionary
var floors: Dictionary
var statuses: Dictionary
var bosses: Dictionary
var abilities: Dictionary
var talents: Dictionary
var biomes: Dictionary
var items: Dictionary
var props: Dictionary
var traps: Dictionary
var elements: Dictionary


func _ready() -> void:
	heroes = load_table("heroes")
	weapons = load_table("weapons")
	templates = load_table("templates")
	casts = load_table("casts")
	slashes = load_table("slashes")
	melee = load_table("melee")
	rarities = load_table("rarities")
	enemies = load_table("enemies")
	floors = load_table("floors")
	statuses = load_table("statuses")
	bosses = load_table("bosses")
	abilities = load_table("abilities")
	talents = load_table("talents")
	biomes = load_table("biomes")
	items = load_table("items")
	props = load_table("props")
	traps = load_table("traps")
	elements = load_table("elements")


static func load_table(table: String) -> Dictionary:
	var result := {}
	var file := FileAccess.open("res://data/%s.csv" % table, FileAccess.READ)
	if file == null:
		push_error("Missing table: " + table)
		return result
	var header := file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() != header.size():
			continue
		var row := {}
		for i in header.size():
			row[header[i]] = line[i].to_float() if line[i].is_valid_float() else line[i]
		result[line[0]] = row
	return result


## Weapon numbers: the template or the cast gives the attack pattern, the rarity scales damage.
func weapon(id: String) -> Dictionary:
	var result: Dictionary = templates[weapons[id]["template"]].duplicate()
	var row: Dictionary = weapons[id]
	# A magic weapon brings its own cast in place of the pattern of its kind.
	if row["cast"] != "":
		result = casts[row["cast"]].duplicate()
		result["cast"] = row["cast"]
	else:
		result["cast"] = ""
	# What a rare melee weapon throws with every hit; it names the weapon's trick.
	var slash: String = row.get("slash", "")
	result["slash"] = slash
	result["slash_energy"] = 0.0
	result["slash_share"] = 0.0
	result["combo"] = false
	if result["kind"] == "melee":
		result["combo"] = melee.get(id, melee[row["template"]])["combo"] == 1
	if slash != "":
		# A fast blade throws weaker and cheaper ones, so that every weapon pays about alike.
		var share := clampf(0.9 / result["rate"], 0.25, 1.0)
		result["slash_share"] = share
		result.merge({"title": slashes[slash]["title"], "does": slashes[slash]["does"],
			"slash_energy": snappedf(slashes[slash]["energy"] * share, 0.1)}, true)
	# An empty status in the weapon row keeps the template's own.
	if row["status"] != "":
		result["status"] = row["status"]
		result["chance"] = row["chance"]
	if row["projectile"] != "":
		result["projectile"] = row["projectile"]
	result.merge({"id": id, "template": row["template"], "name": row["name"], "rarity": row["rarity"], "element": row["element"]}, true)
	result["perk"] = Perks.ALL.get(id, "")
	result["damage"] = result["damage"] * rarities[result["rarity"]]["multiplier"]
	return result
