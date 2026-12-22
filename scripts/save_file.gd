extends RefCounted
## Files that must survive a kill at any moment: written beside, then renamed over.


## A dictionary from disk; empty when there is none or it cannot be read.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


static func write(path: String, value: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(value))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## The binary form keeps grid cells and vectors, which JSON cannot. Objects are never read.
static func read_binary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 8:
		return {}
	var value: Variant = file.get_var()
	return value if value is Dictionary else {}


static func write_binary(path: String, value: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_var(value)
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK
