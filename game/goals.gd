extends RefCounted
## The hall always says what there is to reach for next: now, this run, this week.

const Altar := preload("res://game/altar.gd")
const Meta := preload("res://game/meta.gd")
const Skins := preload("res://game/skins.gd")
const Weekly := preload("res://game/weekly.gd")
const Difficulty := preload("res://game/difficulty.gd")


## One line, the most pressing first; never empty.
static func next() -> String:
	var essence := int(SaveGame.data["essence"])
	var ranks: Array = Altar.NODES.keys().map(func(id: String) -> int: return Altar.rank(id))
	if ranks.max() == 0 and essence >= Altar.COSTS[0]:
		return "You can grow stronger: visit the Altar"
	if int(SaveGame.data["runs"]) == 0:
		return "Step into the portal: your first run"
	var number := Weekly.week()
	if number > 0 and not Weekly.won(number):
		return "Week's challenge: %s (+%d gems)" % [Weekly.named(number), Weekly.GEMS]
	var dye := Skins.closest()
	if dye != "":
		var row: Dictionary = Meta.achievements[Skins.ALL[dye][2]]
		return "%s colours: %s (%d/%d)" % [Skins.ALL[dye][0], String(row["text"]).to_lower(), mini(Meta.value_of(row["stat"]), int(row["goal"])), int(row["goal"])]
	if int(SaveGame.data.get("cleared", -1)) < Difficulty.MAX:
		return "Win on difficulty %d" % Difficulty.highest()
	return "Beat your best time with another hero"
