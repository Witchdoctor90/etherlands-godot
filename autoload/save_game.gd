extends Node
## Local progress (gems live in Store, next to the purchases).

const PATH := "user://save.json"

var data := {"hero": "knight", "coins": 0, "runs": 0, "wins": 0, "best_floor": 0, "total_kills": 0, "xp": 0, "talents": {}}


func _ready() -> void:
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if stored is Dictionary:
		data.merge(stored, true)
	for key: String in data:
		if data[key] is float:
			data[key] = int(data[key])


func save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


func finish_run(run: Dictionary, won: bool) -> void:
	data["runs"] += 1
	data["wins"] += int(won)
	# Half of the coins survive a lost run.
	data["coins"] += run["run_coins"] if won else run["run_coins"] / 2
	data["xp"] += run["xp"]
	data["total_kills"] += run["kills"]
	data["best_floor"] = maxi(data["best_floor"], run["depth"])
	save()


## Level L costs 250 x L experience.
static func level_for(total_xp: int) -> int:
	var level := 1
	while total_xp >= 250 * level:
		total_xp -= 250 * level
		level += 1
	return level
