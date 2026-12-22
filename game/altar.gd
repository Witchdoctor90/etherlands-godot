extends RefCounted
## The altar: permanent ranks bought with essence, the currency that lives between runs.
## Every number of this layer is here, so that the balance is changed in one place.

const Save := preload("res://autoload/save_game.gd")
const MAX_RANK := 5
const COSTS: Array[int] = [150, 250, 400, 650, 1000]
## id -> [name, what a rank adds (shown), value of a rank, icon]
const NODES := {
	"hp": ["Vigour", "+4% max HP", 0.04, "heart"],
	"damage": ["Might", "+2% damage", 0.02, "sword"],
	"energy": ["Focus", "+6% energy", 0.06, "bolt"],
	"armor": ["Bulwark", "+2 armor", 2.0, "armor"],
	"coins": ["Purse", "+25 start coins", 25.0, "coin"],
	"healing": ["Mending", "+8% healing", 0.08, "potion"],
	"luck": ["Fortune", "+4% rarer weapons", 0.04, "star"],
	"wind": ["Second wind", "Rise once with +5% HP", 0.05, "leaf"],
	"guard": ["Blade guard", "+1 shot cut per swing", 1.0, "shieldp"],
}
## Essence for a cleared room; a level of difficulty adds a tenth.
const ROOM := {"fight": 3, "mini": 8, "boss": 20}
const PER_LEVEL := 0.1


static func rank(id: String) -> int:
	return int(SaveGame.data.get("altar", {}).get(id, 0))


static func total(id: String) -> float:
	return rank(id) * float(NODES[id][2])


## The price of the next rank; 0 when the node is full.
static func price(id: String) -> int:
	var have := rank(id)
	return COSTS[have] if have < MAX_RANK else 0


static func buy(id: String) -> bool:
	var cost := price(id)
	if cost == 0 or int(SaveGame.data["essence"]) < cost:
		return false
	SaveGame.data["essence"] -= cost
	var ranks: Dictionary = SaveGame.data.get("altar", {})
	ranks[id] = rank(id) + 1
	SaveGame.data["altar"] = ranks
	SaveGame.save()
	return true


static func room_essence(type: String, level: int) -> int:
	return roundi(ROOM.get(type, 0) * (1.0 + PER_LEVEL * level))


## Paid once, for the first victory on a level of difficulty.
static func first_win(level: int) -> int:
	return 300 + 100 * level
