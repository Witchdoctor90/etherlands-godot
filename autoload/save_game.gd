extends Node
## Local progress (gems live in Store, next to the purchases).

const SaveFile := preload("res://scripts/save_file.gd")
## Progress across runs; the settings of this device lie apart.
const PATH := "user://progress.json"
const SETTINGS_PATH := "user://settings.json"
## The single file of earlier builds: read once and left where it is.
const OLD_PATH := "user://save.json"
const VERSION := 1

## While above zero, save() waits: several changes then land in one write.
var _held := 0

var data := {"hero": "knight", "coins": 0, "runs": 0, "wins": 0, "best_floor": 0, "total_kills": 0, "xp": 0, "talents": {}}


func _ready() -> void:
	load_all()


func load_all() -> void:
	var stored := SaveFile.read(PATH)
	var old := stored.is_empty()
	if old:
		stored = SaveFile.read(OLD_PATH)
	data.merge(stored, true)
	var settings := SaveFile.read(SETTINGS_PATH)
	if not settings.is_empty():
		settings.erase("version")
		data["settings"] = settings
	for key: String in data:
		if data[key] is float:
			data[key] = int(data[key])
	if old and not stored.is_empty():
		save()


func save() -> void:
	if _held > 0:
		return
	var progress := data.duplicate()
	progress.erase("settings")
	progress["version"] = VERSION
	SaveFile.write(PATH, progress)
	var settings: Dictionary = data.get("settings", {}).duplicate()
	settings["version"] = VERSION
	SaveFile.write(SETTINGS_PATH, settings)


func hold() -> void:
	_held += 1


func release() -> void:
	_held -= 1
	save()


## Counts a finished run into the progress. The caller holds the save, see app.gd.
func finish_run(run: Dictionary, won: bool) -> void:
	data["runs"] += 1
	data["wins"] += int(won)
	# Half of the coins survive a lost run.
	data["coins"] += run["run_coins"] if won else run["run_coins"] / 2
	data["xp"] += run["xp"]
	data["total_kills"] += run["kills"]
	data["best_floor"] = maxi(data["best_floor"], run["depth"])


## Level L costs 250 x L experience.
static func level_for(total_xp: int) -> int:
	var level := 1
	while total_xp >= 250 * level:
		total_xp -= 250 * level
		level += 1
	return level
