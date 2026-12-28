extends RefCounted
## Blueprints (found on bosses, forged for essence into start weapons for good)
## and fusion (two weapons of a run become one better one).

const Meta := preload("res://game/meta.gd")
const RANKS: Array[String] = ["common", "rare", "epic", "legend"]
const FORGE_PRICE := {"rare": 300, "epic": 700, "legend": 1500}
const FUSE_PRICE := {"rare": 120, "epic": 200, "legend": 320}


## id -> true once forged.
static func blueprints() -> Dictionary:
	return Meta.section("blueprints")


static func forged(id: String) -> bool:
	return blueprints().get(id, false)


## The rarity of a blueprint a boss of this floor leaves.
static func blueprint_rarity(floor_number: int, chance: float) -> String:
	if floor_number >= 5 or (floor_number >= 4 and chance < 0.3):
		return "legend"
	return "epic" if floor_number >= 3 else "rare"


## A new blueprint of the rarity; "" when all of them are known.
static func find(rarity: String, random: RandomNumberGenerator) -> String:
	var pool: Array = Data.weapons.keys().filter(func(id: String) -> bool:
		return Data.weapons[id]["rarity"] == rarity and not blueprints().has(id))
	if pool.is_empty():
		return ""
	var id: String = pool[random.randi() % pool.size()]
	blueprints()[id] = false
	Meta.save()
	return id


static func forge(id: String) -> bool:
	if not blueprints().has(id) or forged(id) or not Meta.pay(FORGE_PRICE[Data.weapons[id]["rarity"]]):
		return false
	blueprints()[id] = true
	Meta.discover("weapons", id)
	# It is the hero's from now on, but a gift waiting for the next run stays the choice.
	Meta.data()["usual_weapon"] = id
	if not Meta.gifts().has(Meta.data().get("next_weapon", "")):
		Meta.data()["next_weapon"] = id
	Meta.save()
	return true


## The rarity two weapons make: one step above the better one, "" when nothing is above.
static func fused_rarity(a: String, b: String) -> String:
	if not Data.weapons.has(a) or not Data.weapons.has(b):
		return ""
	var best := maxi(RANKS.find(Data.weapons[a]["rarity"]), RANKS.find(Data.weapons[b]["rarity"]))
	return RANKS[best + 1] if best < RANKS.size() - 1 else ""


## The new weapon keeps the type of the one in the hands where it can.
static func fuse(held: String, other: String, random: RandomNumberGenerator) -> String:
	var rarity := fused_rarity(held, other)
	if rarity == "":
		return ""
	var pool: Array = Data.weapons.keys().filter(func(id: String) -> bool: return Data.weapons[id]["rarity"] == rarity)
	var same: Array = pool.filter(func(id: String) -> bool: return Data.weapons[id]["template"] == Data.weapons[held]["template"])
	if not same.is_empty():
		pool = same
	return pool[random.randi() % pool.size()]
