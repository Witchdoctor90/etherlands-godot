extends RefCounted
## Talent trees: what a hero has learnt, what it costs and what it adds up to.

const Save := preload("res://autoload/save_game.gd")


## The two branches of one hero, each in learning order.
static func tree(hero: String) -> Dictionary:
	var result := {"defense": [], "offense": []}
	for id: String in Data.talents:
		var row: Dictionary = Data.talents[id]
		if row["hero"] in ["all", hero]:
			result[row["branch"]].append(row)
	for branch: String in result:
		result[branch].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["order"] < b["order"])
	return result


static func learnt(hero: String) -> Array:
	return SaveGame.data["talents"].get(hero, [])


## Mastery of a hero is bought with essence; each rank gives that hero talent points.
const MASTERY_COSTS: Array[int] = [300, 500, 800, 1200, 1700]
const MASTERY_POINTS: Array[int] = [3, 3, 4, 4, 4]


static func mastery(hero: String) -> int:
	return int(SaveGame.data.get("mastery", {}).get(hero, 0))


static func mastery_price(hero: String) -> int:
	var rank := mastery(hero)
	return MASTERY_COSTS[rank] if rank < MASTERY_COSTS.size() else 0


static func buy_mastery(hero: String) -> bool:
	var cost := mastery_price(hero)
	if cost == 0 or int(SaveGame.data["essence"]) < cost:
		return false
	SaveGame.data["essence"] -= cost
	var ranks: Dictionary = SaveGame.data.get("mastery", {})
	ranks[hero] = mastery(hero) + 1
	SaveGame.data["mastery"] = ranks
	SaveGame.save()
	return true


static func points(hero: String) -> int:
	var total := 0
	for rank in mastery(hero):
		total += MASTERY_POINTS[rank]
	for id: String in learnt(hero):
		total -= int(Data.talents[id]["cost"])
	return total


static func learn(hero: String, id: String) -> bool:
	for branch: Array in tree(hero).values():
		for row: Dictionary in branch:
			if learnt(hero).has(row["id"]):
				continue
			# Only the first unlearnt talent of a branch is open.
			if row["id"] == id and points(hero) >= int(row["cost"]):
				var list := learnt(hero).duplicate()
				list.append(id)
				SaveGame.data["talents"][hero] = list
				SaveGame.save()
				return true
			break
	return false


## Sum of one effect over the learnt talents.
static func total(hero: String, effect: String) -> float:
	var result := 0.0
	for id: String in learnt(hero):
		if Data.talents[id]["effect"] == effect:
			result += Data.talents[id]["value"]
	return result


## Levels add 1% health, damage and speed each, up to 10%.
static func level_bonus() -> float:
	return minf(0.01 * (Save.level_for(SaveGame.data["xp"]) - 1), 0.1)


static func screen(id: String, hero: String) -> Dictionary:
	var row: Dictionary = Data.abilities[hero]
	if id == "HeroDetail":
		var stats: Dictionary = Data.heroes[hero]
		return {"title": stats["name"], "sprite": "hero", "popup": false,
			"lines": ["HP %d   Speed %d   Energy %d   Armor %d" % [stats["hp"], stats["speed"], stats["energy"], stats["armor"]],
				"Skill: %s (%d energy, %d s)" % [row["name"], row["cost"], row["cooldown"]], row["passive_text"],
				"Starts with: %s" % Data.weapons[stats["weapon"]]["name"]],
			"buttons": [["Loadout", "Loadout"], ["Talents (%d pts)" % points(hero), "Talents"], ["Back", "@back"]]}
	if id == "Talents":
		var lines: Array = ["Points: %d" % points(hero)]
		var buttons: Array = []
		var branches := tree(hero)
		for branch: String in branches:
			var names: Array = []
			var open := true
			for talent: Dictionary in branches[branch]:
				var has: bool = learnt(hero).has(talent["id"])
				names.append(("[%s]" if has else "%s") % talent["name"])
				if not has and open:
					open = false
					lines.append("%s - %s (%d pts)" % [talent["name"], talent["text"], talent["cost"]])
					if points(hero) >= int(talent["cost"]):
						buttons.append(["Learn " + talent["name"], "@talent:" + talent["id"]])
			lines.insert(lines.size() - (0 if open else 1), "%s:  %s" % [branch.to_upper(), "  >  ".join(names)])
		buttons.append(["Back", "@back"])
		return {"title": "%s talents" % hero, "sprite": "", "popup": false, "lines": lines, "buttons": buttons}
	return {}
