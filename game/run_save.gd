extends RefCounted
## The run in progress, in its own file: written at safe moments, gone once it is counted.

const Contract := preload("res://game/contract.gd")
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
	var mode: String = saved["mode"]
	var floors: int = int(saved.get("lap", 0)) * 5 + saved["floor_number"]
	var depth: int = 0 if mode in ["rush", "arena", "endless"] else saved["floor_number"] * 10 + saved["stage"]
	return {"run_id": saved["run_id"], "mode": saved["mode"], "won": false, "bosses": saved["bosses_slain"], "kills": saved["kills"],
		"seconds": int(saved["_time"]), "run_coins": int(saved["coins"]), "xp": saved["xp"], "depth": depth, "reached": floors * 10 + saved["stage"], "essence": saved["essence"] - Contract.debt(saved.get("contract", ""), saved.get("bet", {}), saved["essence"]),
		"abandoned": true, "hero": saved.get("hero_id", ""), "wave": int(saved.get("arena_done", 0)),
		"floor": "wave %d" % (int(saved.get("arena_done", 0)) + 1) if mode == "arena" else "%d-%d" % [floors, saved["stage"]]}
