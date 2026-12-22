extends RefCounted
## The run in progress, in its own file: written at safe moments, gone once it is counted.

const SaveFile := preload("res://scripts/save_file.gd")
const PATH := "user://run.bin"
const VERSION := 2


## Empty when there is no run, or it comes from another version of the format.
static func read() -> Dictionary:
	var data := SaveFile.read_binary(PATH)
	return data if data.get("version", 0) == VERSION else {}


static func write(data: Dictionary) -> void:
	data["version"] = VERSION
	SaveFile.write_binary(PATH, data)


static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


## What an unfinished run counts for when it is given up.
static func result_of(saved: Dictionary) -> Dictionary:
	var depth: int = 0 if saved["mode"] == "rush" else saved["floor_number"] * 10 + saved["stage"]
	return {"run_id": saved["run_id"], "mode": saved["mode"], "won": false, "bosses": saved["bosses_slain"], "kills": saved["kills"],
		"seconds": int(saved["_time"]), "run_coins": int(saved["coins"]), "xp": saved["xp"], "depth": depth, "essence": saved["essence"],
		"abandoned": true, "hero": saved.get("hero_id", ""), "floor": "%d-%d" % [saved["floor_number"], saved["stage"]]}
