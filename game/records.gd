extends RefCounted
## The best each hero has done: kept per hero, written when a run is counted.


static func of(hero: String) -> Dictionary:
	return SaveGame.data.get("records", {}).get(hero, {})


static func add(result: Dictionary, difficulty: int) -> void:
	var hero := String(result.get("hero", ""))
	if hero == "":
		return
	var all: Dictionary = SaveGame.data.get("records", {})
	var row: Dictionary = all.get(hero, {})
	row["runs"] = int(row.get("runs", 0)) + 1
	row["combo"] = maxi(int(row.get("combo", 0)), int(result.get("best_combo", 0)))
	row["depth"] = maxi(int(row.get("depth", 0)), int(result.get("depth", 0)))
	if result.get("won", false):
		row["wins"] = int(row.get("wins", 0)) + 1
		# Time and level speak of the full dungeon; the other modes are shorter or have rules of their own.
		if result.get("mode", "") == "":
			var time := int(result.get("seconds", 0))
			if int(row.get("time", 0)) == 0 or time < int(row["time"]):
				row["time"] = time
			row["level"] = maxi(int(row.get("level", -1)), difficulty)
	all[hero] = row
	SaveGame.data["records"] = all


static func clock(seconds: int) -> String:
	return "%02d:%02d" % [seconds / 60, seconds % 60] if seconds > 0 else "-"


static func floor_name(depth: int) -> String:
	return "%d-%d" % [depth / 10, depth % 10] if depth > 0 else "-"
