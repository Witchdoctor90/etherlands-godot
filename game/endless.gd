extends RefCounted
## The dungeon without a bottom, open after the good ending: five floors over and over,
## every round of them harder. Full waves from the first room, one life, no gems; the
## record is the deepest floor reached.

const Save := preload("res://autoload/save_game.gd")
## Foes from the first room, and what every finished round of five floors adds.
const STRENGTH := 1.25
const STRONGER := 0.5
const CROWD := 1.35
const BIGGER := 0.25
const WAVES := 3


static func open() -> bool:
	return SaveGame.data.get("good_ending", false)


static func hardness(lap: int) -> float:
	return STRENGTH + STRONGER * lap


static func crowd(lap: int) -> float:
	return CROWD + BIGGER * lap


## The record as "floor-stage", kept as one number.
static func record() -> String:
	var best := int(SaveGame.data.get("endless_best", 0))
	return "%d-%d" % [best / 10, best % 10] if best > 0 else ""
