extends Node
## Local progress (gems live in Store, next to the purchases).

const PATH := "user://save.json"

var data := {"hero": "knight", "coins": 0, "runs": 0, "wins": 0, "best": 0, "total_kills": 0}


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
	data["coins"] += run["run_coins"]
	data["total_kills"] += run["kills"]
	data["best"] = maxi(data["best"], run["wave"])
	save()
