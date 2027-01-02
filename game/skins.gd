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

## Gems for an outfit of each rank.
const PRICES := {"epic": 400, "legendary": 900, "mythic": 1500}
const RANKS := ["epic", "legendary", "mythic"]
## hero -> ids of the outfits the pack draws for them, from the plainest to the rarest
const OUTFITS := {"knight": ["sun", "frost", "deep", "wall", "wyrm"], "mage": ["star", "sand", "plague"],
	"archer": ["forest", "rain", "horizon"], "rogue": ["raven", "mask", "kintsugi", "ninelives"],
	"priest": ["bell", "harvest", "doves"], "engineer": ["storm", "toy", "mk2"]}
const OUTFIT_NAMES := {"sun": "Sun Warden", "frost": "Frost King", "deep": "Ferryman's Bell", "wall": "The Unfallen Wall", "wyrm": "Wyrmheart",
	"star": "Star Archmage", "sand": "Sand Reader", "plague": "Plague Alchemist",
	"forest": "Lady of the Wood", "rain": "Rain Walker", "horizon": "Far Horizon",
	"raven": "Night Raven", "mask": "Last Masquerade", "kintsugi": "Golden Seams", "ninelives": "Nine Lives",
	"bell": "High Bellringer", "harvest": "Harvest Saint", "doves": "Brother of Doves",
	"storm": "Storm Titan", "toy": "The Toymaker", "mk2": "Heart Mk. II"}
## Who the hero is in it.
const TALES := {
	"sun": "The dawn he once swore to stand guard for.",
	"frost": "Winter took the throne, and the crown fitted.",
	"deep": "He went down for those who still rang from below.",
	"wall": "The gate fell once. So he became the city that did not.",
	"wyrm": "A dragon's fire sleeps behind the bars of his chest.",
	"star": "He charts the sky as it was before it broke.",
	"sand": "The desert wipes out every word. He reads faster.",
	"plague": "He looked for a cure and found everything else.",
	"forest": "The wood remembers her name, and answers to it.",
	"rain": "She walks where plain rain still falls.",
	"horizon": "She kept everyone at a distance. Now it lives in her cloak.",
	"raven": "No one sees her come. They only count the feathers.",
	"mask": "On the night of the sundering there was a ball. She never took off the mask.",
	"kintsugi": "What is broken can be mended with gold.",
	"ninelives": "She stole one life from the Lucky Cat. He laughed and gave her the rest.",
	"bell": "While the bell rings, somebody is still alive.",
	"harvest": "As long as there is bread there is hope. He gave away the last.",
	"doves": "He never shut the door, and they all came back to him.",
	"storm": "He built a coat for the thunder and got in himself.",
	"toy": "His machines were made for one thing only: to make children laugh.",
	"mk2": "He set out to build a better Heart. He very nearly did.",
}
const LEGENDARY := ["wall", "plague", "horizon", "kintsugi", "doves", "mk2"]
const MYTHIC := ["wyrm", "ninelives"]
## Not sold: the last reward of a season pass.
const OF_PASS := ["frost", "rain", "toy"]
## What hangs from the weapon of whoever wears one of these.
const CHARMS := {"wall": "charm-gate-key", "kintsugi": "charm-paper-crane", "horizon": "charm-little-bell",
	"plague": "charm-shard-drop", "mk2": "charm-shard-drop", "wyrm": "charm-shard-drop", "ninelives": "charm-shard-drop"}
## How foes leave this world before the one who wears it.
const FAREWELLS := {"doves": "farewell-white-ravens"}
## Pixels from the middle of an outfit's turret to its muzzle.
const MUZZLES := {"mk2": 17.0, "toy": 14.0}

## The second form of a mythic outfit is on: from the first boss of a run to its end.
static var second := false


static func rank(outfit: String) -> String:
	return "mythic" if outfit in MYTHIC else "legendary" if outfit in LEGENDARY else "epic"


static func price(outfit: String) -> int:
	return PRICES[rank(outfit)]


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
		if not sold(id) or not Store.spend(price(id)):
			return false
		award(id)
	put_on(hero, "" if outfit(hero) == id else id)
	return true


## "" for the hero's own clothes.
static func put_on(hero: String, id: String) -> void:
	var chosen: Dictionary = SaveGame.data.get("outfit", {})
	chosen[hero] = id
	SaveGame.data["outfit"] = chosen
	SaveGame.save()


## The strip of an outfit for one animation: in its second form when that one is on.
## "" when the pack draws none for it.
static func drawn(hero: String, animation: String, id: String, form2 := false) -> String:
	var sprite := "hero-%s-%s-skin-%s" % [hero, animation, id] + ("-form2" if form2 and id in MYTHIC else "")
	return sprite if id != "" and SpriteLibrary.has(sprite) else ""


## The strip a hero shows for one of their animations.
static func strip(hero: String, animation: String) -> String:
	var suit := drawn(hero, animation, outfit(hero), second)
	return suit if suit != "" else "hero-%s-%s" % [hero, animation]


## The layer with the hero in a picture over the whole screen, in the outfit where it is drawn.
static func scene(sprite: String, hero: String) -> String:
	var layer := "%s-hero-%s" % [sprite, hero]
	var id := outfit(hero)
	for suit: String in ["-skin-" + id + "-form2", "-skin-" + id]:
		if id != "" and (second or not suit.ends_with("-form2")) and SpriteLibrary.has(layer + suit):
			return layer + suit
	return layer


## The glow that lies over a strip of a rare outfit, "" when it has none.
static func light(sprite: String) -> String:
	return sprite + "-light" if "-skin-" in sprite and SpriteLibrary.has(sprite + "-light") else ""


static func face(hero: String) -> String:
	var id := outfit(hero)
	return face_of(hero, id, second) if id != "" else "por-hero-" + hero


static func face_of(hero: String, id: String, form2 := false) -> String:
	return "por-%s-skin-%s" % [hero, id] + ("-form2" if form2 and id in MYTHIC else "")


## The strip in which the hero turns into the second form, "" for outfits that have one only.
static func turning(hero: String) -> String:
	var sprite := "hero-%s-transform-skin-%s" % [hero, outfit(hero)]
	return sprite if outfit(hero) in MYTHIC and SpriteLibrary.has(sprite) else ""


## The effect an outfit brings for this moment, "" when the hero wears none.
static func effect(hero: String, kind: String) -> String:
	var id := outfit(hero)
	if id == "":
		return ""
	var sprite := "fx-%s-skin-%s-%s" % [hero, id, kind]
	return sprite if SpriteLibrary.has(sprite) else ""
