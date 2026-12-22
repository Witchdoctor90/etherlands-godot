extends RefCounted
## What happened on this device, one JSON line per event, so that balance is set from
## real runs and not from guesses. Nothing leaves the phone unless the player copies it.

const PATH := "user://journal.jsonl"
## Older lines are dropped past this size; a run is about 300 bytes.
const LIMIT := 150000


static func write(event: String, data: Dictionary = {}) -> void:
	var line := {"e": event, "at": Time.get_datetime_string_from_system()}
	line.merge(data)
	var lines := text()
	lines += JSON.stringify(line) + "\n"
	if lines.length() > LIMIT:
		lines = lines.substr(lines.find("\n", lines.length() - LIMIT) + 1)
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(lines)


static func text() -> String:
	return FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else ""


static func runs() -> int:
	return text().count("\"e\":\"run\"")
