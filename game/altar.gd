extends RefCounted
## The altar: permanent ranks bought with essence, the currency that lives between runs.
## Every number of this layer is here, so that the balance is changed in one place.

const Save := preload("res://autoload/save_game.gd")
const MAX_RANK := 5
const COSTS: Array[int] = [100, 200, 350, 600, 1000]
## id -> [name, what a rank adds (shown), value of a rank, icon]
const NODES := {
	"damage": ["Might", "+4% damage", 0.04, "sword"],
	"wind": ["Second wind", "Rise once with +5% HP", 0.05, "leaf"],
	"hp": ["Vigour", "+12% max HP", 0.12, "heart"],
	"armor": ["Bulwark", "+5 armor", 5.0, "armor"],
	"energy": ["Focus", "+6% energy", 0.06, "bolt"],
	"healing": ["Mending", "+8% healing", 0.08, "potion"],
	"coins": ["Purse", "+15 start coins", 15.0, "coin"],
	"luck": ["Fortune", "+4% rarer weapons", 0.04, "star"],
	"guard": ["Blade guard", "+1 shot cut per swing", 1.0, "shieldp"],
}
## Only one node of a pair works at a time; both can be owned, and switching is free.
const PAIRS: Array[Array] = [["damage", "wind"], ["hp", "armor"], ["energy", "healing"], ["coins", "luck"]]
## What is left to buy when every node is full: ranks without an end, each a little dearer than the last.
const DEEP := "deep"
const DEEP_ROW := ["The Deep", "+0.5% damage and HP", 0.005, "rune"]
const DEEP_COST := 1000
const DEEP_STEP := 100
## The endless dungeon pays as if every round of five floors were this many levels harder.
const LAP_LEVELS := 3
## Essence for a cleared room; a level of difficulty adds a tenth.
const ROOM := {"fight": 8, "mini": 20, "boss": 40}
const PER_LEVEL := 0.1


static func rank(id: String) -> int:
	return int(SaveGame.data.get("altar", {}).get(id, 0))


## What the node gives now: nothing while its pair is working instead.
static func total(id: String) -> float:
	return rank(id) * float(NODES[id][2]) if active(id) else 0.0


static func pair(id: String) -> Array:
	for both: Array in PAIRS:
		if id in both:
			return both
	return []


static func partner(id: String) -> String:
	for other: String in pair(id):
		if other != id:
			return other
	return ""


## An unpaired node always works; of a pair, the chosen one, or else the stronger.
static func active(id: String) -> bool:
	var both := pair(id)
	if both.is_empty():
		return true
	var chosen: String = SaveGame.data.get("altar_on", {}).get(both[0], "")
	if chosen == "" or rank(chosen) == 0:
		chosen = both[1] if rank(both[1]) > rank(both[0]) else both[0]
	return chosen == id


## Puts an owned node to work in place of its pair.
static func choose(id: String) -> bool:
	if pair(id).is_empty() or rank(id) == 0:
		return false
	_remember(id)
	SaveGame.save()
	return true


static func _remember(id: String) -> void:
	var chosen: Dictionary = SaveGame.data.get("altar_on", {})
	chosen[pair(id)[0]] = id
	SaveGame.data["altar_on"] = chosen


static func full() -> bool:
	return NODES.keys().all(func(id: String) -> bool: return rank(id) >= MAX_RANK)


## What the ranks without an end add to damage and to health.
static func deep() -> float:
	return rank(DEEP) * float(DEEP_ROW[2])


static func row(id: String) -> Array:
	return DEEP_ROW if id == DEEP else NODES[id]


## The price of the next rank; 0 when there is none to buy.
static func price(id: String) -> int:
	if id == DEEP:
		return DEEP_COST + DEEP_STEP * rank(id) if full() else 0
	var have := rank(id)
	return COSTS[have] if have < MAX_RANK else 0


static func buy(id: String) -> bool:
	var cost := price(id)
	if cost == 0 or int(SaveGame.data["essence"]) < cost:
		return false
	SaveGame.data["essence"] -= cost
	# A purchase never takes the working node of a pair away from the player.
	if not pair(id).is_empty() and not SaveGame.data.get("altar_on", {}).has(pair(id)[0]):
		_remember(partner(id) if rank(partner(id)) > 0 else id)
	var ranks: Dictionary = SaveGame.data.get("altar", {})
	ranks[id] = rank(id) + 1
	SaveGame.data["altar"] = ranks
	SaveGame.save()
	return true


static func room_essence(type: String, level: int) -> int:
	return roundi(ROOM.get(type, 0) * (1.0 + PER_LEVEL * level))


## Paid once, for the first victory on a level of difficulty.
static func first_win(level: int) -> int:
	return 150 + 100 * level
