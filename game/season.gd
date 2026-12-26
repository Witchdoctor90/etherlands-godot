extends RefCounted
## The pass of the month: its name and the look that waits at its end. The list comes
## with the game and is refreshed from the repository, so a month can be renamed or given
## another prize without a new build. A month nobody wrote down still has a season.

const Skins := preload("res://game/skins.gd")
const BUNDLED := "res://data/season.json"
const CACHE := "user://season.json"
const URL := "https://raw.githubusercontent.com/Witchdoctor90/etherlands-godot/main/data/season.json"
## Nothing bigger than this is taken for a list of seasons.
const LIMIT := 32 * 1024
const NAME_LENGTH := 24

static var _table: Dictionary = {}


## The month that is on, "YYYY-MM".
static func month() -> String:
	return Time.get_date_string_from_system().left(7)


## Rows of a list that can be trusted: a known hero, a known look, a short name.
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
		if not row is Dictionary or not row.get("name") is String or not row.get("hero") is String or not row.get("look") is String:
			continue
		if Data.heroes.has(row["hero"]) and Skins.LOOKS.has(row["look"]):
			good[String(key)] = {"name": String(row["name"]).left(NAME_LENGTH), "hero": row["hero"], "look": row["look"]}
	return good


static func table() -> Dictionary:
	if _table.is_empty():
		_table = read(FileAccess.get_file_as_string(BUNDLED))
		if FileAccess.file_exists(CACHE):
			_table.merge(read(FileAccess.get_file_as_string(CACHE)), true)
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
	var number := id.get_slice("-", 0).to_int() * 12 + id.get_slice("-", 1).to_int()
	var heroes: Array = Data.heroes.keys()
	var hero: String = heroes[number % heroes.size()]
	var looks: Array = Skins.LOOKS.keys()
	return {"name": "%s'S MONTH" % String(Data.heroes[hero]["name"]).to_upper(), "hero": hero,
		"look": looks[number / heroes.size() % looks.size()]}


## Days left, the one going included.
static func days_left() -> int:
	var now := Time.get_date_dict_from_system()
	var year: int = now["year"]
	var next: int = now["month"] + 1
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
