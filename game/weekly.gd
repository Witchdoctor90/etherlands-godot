extends RefCounted
## The challenge of the week: the same dungeon for seven days, with rules of its own.
## Everything follows from the date, which the network tells.

const Clock := preload("res://game/clock.gd")

## id -> [name, what it does]
const BOONS := {
	"purse": ["Full purse", "start with 150 coins"],
	"armed": ["Armed", "an epic second weapon"],
	"brute": ["Brute", "+40% damage"],
}
const HARDSHIPS := {
	"glass": ["Glass", "-40% max HP"],
	"swarm": ["Swarm", "more foes in a room"],
	"titans": ["Titans", "foes have +50% HP"],
	"hail": ["Hail", "enemy shots fly faster"],
	"drought": ["Drought", "healing is halved"],
	"onslaught": ["Onslaught", "three waves"],
	"fury": ["Fury", "bosses start enraged"],
	"thirst": ["Thirst", "-40% energy"],
}
const ESSENCE := 300
const GEMS := 10
const DAY := 86400


## Weeks since 1970, turning over on Monday; 0 while the time is not known.
static func week(date := "") -> int:
	if date == "":
		date = Clock.date()
	if date == "":
		return 0
	var days := int(Time.get_unix_time_from_datetime_string(date + "T00:00:00")) / DAY
	# 1 January 1970 was a Thursday.
	return (days + 3) / 7


static func days_left(date := "") -> int:
	if date == "":
		date = Clock.date()
	if date == "":
		return 0
	var days := int(Time.get_unix_time_from_datetime_string(date + "T00:00:00")) / DAY
	return 7 - (days + 3) % 7


## One gift and two hardships.
static func rules(number: int) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash([number, "weekly"])
	var gifts: Array = BOONS.keys()
	var hard: Array = HARDSHIPS.keys()
	var result := [gifts[random.randi() % gifts.size()]]
	for i in 2:
		result.append(hard.pop_at(random.randi() % hard.size()))
	return result


static func named(number: int) -> String:
	return ", ".join(rules(number).map(func(id: String) -> String: return BOONS.get(id, HARDSHIPS.get(id))[0]))


static func told(number: int) -> String:
	return " · ".join(rules(number).map(func(id: String) -> String: return BOONS.get(id, HARDSHIPS.get(id))[1]))


static func won(number: int) -> bool:
	return number > 0 and int(SaveGame.data.get("weekly_won", 0)) == number


## Counts a victory; true when it is the first one of its week and is to be paid.
static func finish(number: int, seconds: int) -> bool:
	var best: Dictionary = SaveGame.data.get("weekly_best", {})
	if int(best.get("week", 0)) != number or seconds < int(best.get("time", 0)):
		SaveGame.data["weekly_best"] = {"week": number, "time": seconds}
	if won(number):
		return false
	SaveGame.data["weekly_won"] = number
	return true


static func best_time(number: int) -> int:
	var best: Dictionary = SaveGame.data.get("weekly_best", {})
	return int(best.get("time", 0)) if int(best.get("week", 0)) == number else 0
