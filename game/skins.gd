extends RefCounted
## Colours a hero may wear, each earned by an achievement. A dye repaints the body and
## keeps its light and shade; any hero may wear any dye that has been earned.

const Meta := preload("res://game/meta.gd")
## id -> [name, dye (alpha is its strength), achievement]
const ALL := {
	"gilded": ["Gilded", Color(1.0, 0.78, 0.2, 0.75), "wins1"],
	"crimson": ["Crimson", Color(0.95, 0.2, 0.25, 0.7), "boss2"],
	"frost": ["Frost", Color(0.45, 0.8, 1.0, 0.7), "explorer"],
	"verdant": ["Verdant", Color(0.35, 0.85, 0.4, 0.7), "slayer2"],
	"shadow": ["Shadow", Color(0.3, 0.2, 0.55, 0.85), "runs3"],
	"spectral": ["Spectral", Color(0.75, 1.0, 0.95, 0.85), "untouchable"],
}


## The colour that comes with the Keeper's Oath.
const OATH := "oath"
const OATH_ROW := ["Keeper", Color(0.3, 0.95, 0.9, 0.72)]


static func colour(id: String) -> Array:
	return OATH_ROW if id == OATH else ALL[id]


static func earned(id: String) -> bool:
	if id == OATH:
		return Store.oath
	return Meta.done(ALL[id][2])


## What the hero wears, "" for their own colours.
static func worn(hero: String) -> String:
	var id := String(SaveGame.data.get("skins", {}).get(hero, ""))
	return id if (ALL.has(id) or id == OATH) and earned(id) else ""


static func dye(hero: String) -> Color:
	var id := worn(hero)
	return colour(id)[1] if id != "" else Color.TRANSPARENT


static func title(hero: String) -> String:
	var id := worn(hero)
	return colour(id)[0] if id != "" else "Own colours"


## Puts a dye on; "" for the hero's own colours. One not earned stays off.
static func wear(hero: String, id: String) -> void:
	if id != "" and not earned(id):
		return
	var chosen: Dictionary = SaveGame.data.get("skins", {})
	chosen[hero] = id
	SaveGame.data["skins"] = chosen
	SaveGame.save()


static func count() -> int:
	return ALL.keys().filter(func(id: String) -> bool: return earned(id)).size()


## The dye closest to being earned, "" when all are.
static func closest() -> String:
	var best := ""
	var share := -1.0
	for id: String in ALL:
		if earned(id):
			continue
		var row: Dictionary = Meta.achievements[ALL[id][2]]
		var done := Meta.value_of(row["stat"]) / float(row["goal"])
		if done > share:
			share = done
			best = id
	return best


# --- outfits: a shape of its own, with its own trail and ability effects ---

const PRICE := 400
## hero -> ids of the outfits the pack draws for them
const OUTFITS := {"knight": ["sun", "frost"], "mage": ["star"], "archer": ["forest"], "rogue": ["raven"], "priest": ["bell"], "engineer": ["storm"]}
const OUTFIT_NAMES := {"sun": "Sun Warden", "frost": "Frost King", "star": "Star Archmage", "forest": "Lady of the Wood",
	"raven": "Night Raven", "bell": "High Bellringer", "storm": "Storm Titan"}
## Never sold: the last reward of a season pass.
const OF_PASS := ["frost"]


static func owned(outfit: String) -> bool:
	return SaveGame.data.get("outfits", []).has(outfit)


static func sold(outfit: String) -> bool:
	return not outfit in OF_PASS


## The hero an outfit is made for, "" when there is no such outfit.
static func wearer(outfit: String) -> String:
	for hero: String in OUTFITS:
		if outfit in OUTFITS[hero]:
			return hero
	return ""


## Given, not bought; false when it was there already.
static func award(outfit: String) -> bool:
	if owned(outfit):
		return false
	var list: Array = SaveGame.data.get("outfits", [])
	list.append(outfit)
	SaveGame.data["outfits"] = list
	return true


## What the hero is dressed in, "" for their own clothes.
static func outfit(hero: String) -> String:
	var id := String(SaveGame.data.get("outfit", {}).get(hero, ""))
	return id if OUTFITS.get(hero, []).has(id) and owned(id) else ""


## Buys the outfit if it is not owned yet, then puts it on; choosing the one on takes it off.
static func dress(hero: String, id: String) -> bool:
	if not OUTFITS.get(hero, []).has(id):
		return false
	if not owned(id):
		if not sold(id) or not Store.spend(PRICE):
			return false
		var list: Array = SaveGame.data.get("outfits", [])
		list.append(id)
		SaveGame.data["outfits"] = list
	var chosen: Dictionary = SaveGame.data.get("outfit", {})
	chosen[hero] = "" if outfit(hero) == id else id
	SaveGame.data["outfit"] = chosen
	SaveGame.save()
	return true


## The strip a hero shows for one of their animations.
static func strip(hero: String, animation: String) -> String:
	var id := outfit(hero)
	return "hero-%s-%s" % [hero, animation] + ("-skin-" + id if id != "" else "")


static func face(hero: String) -> String:
	var id := outfit(hero)
	return "por-%s-skin-%s" % [hero, id] if id != "" else "por-hero-" + hero


## The effect an outfit brings for this moment, "" when the hero wears none.
static func effect(hero: String, kind: String) -> String:
	var id := outfit(hero)
	if id == "":
		return ""
	var sprite := "fx-%s-skin-%s-%s" % [hero, id, kind]
	return sprite if SpriteLibrary.has(sprite) else ""
