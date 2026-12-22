extends RefCounted
## Ten levels above the normal game. Each adds one rule and keeps all the earlier ones;
## winning a level opens the next.

const Save := preload("res://autoload/save_game.gd")
const MAX := 10
const RULES: Array[String] = [
	"The dungeon as it is",
	"More foes in every room",
	"Foes hit 20% harder",
	"Everything sold costs 30% more",
	"Healing is 30% weaker",
	"Bosses rage earlier",
	"Enemy shots fly 20% faster",
	"Three waves instead of two",
	"Heroes have 15% less health",
	"One more foe may attack at once",
	"Bosses start enraged",
]
## Enemy health grows a little each level, never enough to drag a fight out.
const HEALTH_STEP := 0.05


static func highest() -> int:
	return mini(int(SaveGame.data.get("cleared", -1)) + 1, MAX)


static func selected() -> int:
	return clampi(int(SaveGame.data.get("difficulty", 0)), 0, highest())


static func select(level: int) -> void:
	SaveGame.data["difficulty"] = clampi(level, 0, highest())
	SaveGame.save()


## A won run: opens the next level and moves the choice up to it.
static func won(level: int) -> void:
	if level <= int(SaveGame.data.get("cleared", -1)):
		return
	SaveGame.data["cleared"] = level
	SaveGame.data["difficulty"] = mini(level + 1, MAX)
	SaveGame.save()


static func health(level: int) -> float:
	return 1.0 + HEALTH_STEP * level


static func budget(level: int) -> float:
	return 1.2 if level >= 1 else 1.0


static func damage(level: int) -> float:
	return 1.2 if level >= 2 else 1.0


static func prices(level: int) -> float:
	return 1.3 if level >= 3 else 1.0


static func healing(level: int) -> float:
	return 0.7 if level >= 4 else 1.0


## Share of health below which a boss is enraged.
static func rage_at(level: int) -> float:
	return 1.1 if level >= 10 else 0.6 if level >= 5 else 0.35


static func shot_speed(level: int) -> float:
	return 1.2 if level >= 6 else 1.0


static func waves(level: int) -> int:
	return 3 if level >= 7 else 2


static func max_health(level: int) -> float:
	return 0.85 if level >= 8 else 1.0


static func attackers(level: int) -> int:
	return 1 if level >= 9 else 0
