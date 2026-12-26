extends RefCounted
## Colours a hero may wear, each earned by an achievement. A dye repaints the body and
## keeps its light and shade; any hero may wear any dye that has been earned.
##
## A look is another shape of one hero, bought for gems (or given by a season). It changes
## nothing but the picture, and a dye goes over it as over the hero's own.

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


## id -> [name, price in gems]
const LOOKS := {"skin2": ["Look II", 150], "skin3": ["Look III", 300]}


static func owns(hero: String, look: String) -> bool:
	return "%s-%s" % [hero, look] in SaveGame.data.get("looks_owned", [])


## The look the hero wears, "" for their own.
static func look(hero: String) -> String:
	var id := String(SaveGame.data.get("looks", {}).get(hero, ""))
	return id if LOOKS.has(id) and owns(hero, id) else ""


## The sprite of one of a hero's animations in a look ("" for their own).
static func sprite(hero: String, anim: String, worn_look: String) -> String:
	return "hero-%s-%s" % [hero, anim] + ("" if worn_look == "" else "-%s-bare" % worn_look)


## A look becomes the hero's; false when it already was.
static func give_look(hero: String, id: String) -> bool:
	if owns(hero, id):
		return false
	var owned: Array = SaveGame.data.get("looks_owned", [])
	owned.append("%s-%s" % [hero, id])
	SaveGame.data["looks_owned"] = owned
	SaveGame.save()
	return true


static func buy_look(hero: String, id: String) -> bool:
	if owns(hero, id) or not Store.spend(LOOKS[id][1]):
		return false
	give_look(hero, id)
	wear_look(hero, id)
	return true


## Puts a look on; "" for the hero's own shape. One not owned stays off.
static func wear_look(hero: String, id: String) -> void:
	if id != "" and not owns(hero, id):
		return
	var chosen: Dictionary = SaveGame.data.get("looks", {})
	chosen[hero] = id
	SaveGame.data["looks"] = chosen
	SaveGame.save()


static func earned(id: String) -> bool:
	return Meta.done(ALL[id][2])


## What the hero wears, "" for their own colours.
static func worn(hero: String) -> String:
	var id := String(SaveGame.data.get("skins", {}).get(hero, ""))
	return id if ALL.has(id) and earned(id) else ""


static func dye(hero: String) -> Color:
	var id := worn(hero)
	return ALL[id][1] if id != "" else Color.TRANSPARENT


static func title(hero: String) -> String:
	var id := worn(hero)
	return ALL[id][0] if id != "" else "Own colours"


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
