extends RefCounted
## The pass of a season, which lasts two months, and its name. The list comes with the game and is refreshed from
## the repository, so a season can be renamed without a new build. A season nobody wrote
## down still has a season.

const Clock := preload("res://game/clock.gd")
const BUNDLED := "res://data/season.json"
const CACHE := "user://season.json"
const URL := "https://raw.githubusercontent.com/Witchdoctor90/etherlands-godot/main/data/season.json"
## Nothing bigger than this is taken for a list of seasons.
const LIMIT := 32 * 1024
const NAME_LENGTH := 24

static var _table: Dictionary = {}


## The season that is on, by its first month, "YYYY-MM": January, March, May and so on.
static func month() -> String:
	var date := Clock.date()
	var number := int(date.get_slice("-", 1))
	return "%s-%02d" % [date.left(4), number - (number + 1) % 2]


## Rows of a list that can be trusted: a short name.
static func read(text: String) -> Dictionary:
	var parser := JSON.new()
	if text.length() > LIMIT or parser.parse(text) != OK or not parser.data is Dictionary:
		return {}
	var listed: Variant = parser.data.get("seasons")
	if not listed is Dictionary:
		return {}
	var good := {}
	for key: Variant in listed:
		var row: Variant = listed[key]
		if row is Dictionary and row.get("name") is String:
			good[String(key)] = {"name": String(row["name"]).left(NAME_LENGTH), "outfit": String(row.get("outfit", ""))}
	return good


static func table() -> Dictionary:
	if _table.is_empty():
		_table = read(FileAccess.get_file_as_string(BUNDLED))
		if FileAccess.file_exists(CACHE):
			var newer := read(FileAccess.get_file_as_string(CACHE))
			for key: String in newer:
				# An older list may say nothing of an outfit the game knows of.
				if newer[key]["outfit"] == "" and _table.has(key):
					newer[key]["outfit"] = _table[key]["outfit"]
			_table.merge(newer, true)
	return _table


## Takes a newer list; false when there is nothing good in it.
static func take(text: String) -> bool:
	if read(text).is_empty():
		return false
	var file := FileAccess.open(CACHE, FileAccess.WRITE)
	if file:
		file.store_string(text)
		file.close()
	_table = {}
	return true


static func of(which := "") -> Dictionary:
	var id := which if which != "" else month()
	if table().has(id):
		return table()[id]
	return {"name": "NEW SEASON", "outfit": ""}


## Days left, the one going included.
static func days_left() -> int:
	var now := Time.get_date_dict_from_unix_time(Clock.now())
	var year: int = now["year"]
	var next: int = now["month"] + 1 + int(now["month"]) % 2
	if next > 12:
		next = 1
		year += 1
	var end := Time.get_unix_time_from_datetime_dict({"year": year, "month": next, "day": 1})
	var today := Time.get_unix_time_from_datetime_dict({"year": now["year"], "month": now["month"], "day": now["day"]})
	return int((end - today) / 86400)


## Asks for the newest list; with no network the one at hand stays.
static func refresh(host: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var request := HTTPRequest.new()
	request.timeout = 10.0
	request.body_size_limit = LIMIT
	host.add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			take(body.get_string_from_utf8())
		request.queue_free())
	if request.request(URL) != OK:
		request.queue_free()
