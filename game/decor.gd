extends RefCounted
## What stands along the walls of a room, and why: every room is one scene of its place. A scene is
## a row under each half of the back wall, mirrored if there is only one; a lower row; a pair at the
## sides; a heap in a corner; lights beside the doors, so that light leads out; and one large thing to
## look at where no door is in its way. The middle stays free for the fight.

const Room := preload("res://game/room.gd")
const STEP := 18.0
## Names are looked up in the place first, then in the common furniture. "_" is a gap.
const SCENES := {
	"dungeon": [
		{"rows": ["bed candle bed _ bed candle bed", "weapons armor weapons _ armor weapons"], "low": "table chair _ barrel barrel", "side": "armor", "heap": "crate crate barrel", "door": "torch-fire"},
		{"rows": ["cage chains cage _ cage chains cage"], "low": "hay bones _ hay", "side": "chains", "heap": "skulls bones web", "door": "torch-fire"},
		{"rows": ["candelabra idol candelabra"], "low": "chair chair chair _ chair chair chair", "side": "statue-knight", "heap": "candle candle", "door": "candelabra", "big": "big-throne"},
		{"rows": ["cauldron sack sack _ table chair", "barrel barrel crate _ hay sack"], "low": "chair table chair", "side": "sack", "heap": "barrel crate sack", "door": "torch-fire"}],
	"cave": [
		{"wild": 1, "rows": ["log campfire log", "crate rocks crate"], "low": "rocks mush", "side": "stalag", "heap": "stalag rock rocks", "door": "brazier", "big": "big-spire"},
		{"wild": 1, "rows": ["stalag crystal stalag _ crystal rock"], "low": "rocks mush rocks", "side": "crystal", "heap": "stalag stalag rock", "door": "brazier", "big": "big-spire"},
		{"wild": 1, "rows": ["bones rock bones _ stalag bones"], "low": "bones _ rocks", "side": "mush", "heap": "rock rocks stalag", "door": "brazier"}],
	"garden": [
		{"rows": ["topiary flowers topiary _ topiary flowers topiary"], "low": "bush bush _ bush bush", "side": "statue", "heap": "tree bush flowers", "door": "pillar", "big": "big-fountain"},
		{"wild": 1, "rows": ["tree bush tree _ flowers tree"], "low": "flowers log flowers", "side": "bush", "heap": "tree tree bush", "door": "pillar"},
		{"rows": ["bench flowers bench _ flowers bench"], "low": "flowers bush flowers", "side": "topiary", "heap": "tree flowers bush", "door": "statue", "big": "big-fountain"}],
	"mines": [
		{"rows": ["beam cart ore _ beam cart ore", "beam pick ore _ beam rocks"], "low": "cart ore ore", "side": "pillar", "heap": "crate crate rocks", "door": "torch-fire", "big": "big-geode"},
		{"rows": ["crate crate log _ crate crate"], "low": "log log _ crate", "side": "beam", "heap": "crate crate crate", "door": "torch-fire"},
		{"wild": 1, "rows": ["rocks rock rocks _ bones pick"], "low": "rock bones rocks", "side": "ore", "heap": "rock rocks ore", "door": "torch-fire", "big": "big-geode"}],
	"graveyard": [
		{"rows": ["tomb tomb cross tomb tomb"], "low": "tomb tomb _ tomb tomb", "side": "lantern", "heap": "deadtree rocks", "door": "lantern", "big": "big-mausoleum"},
		{"rows": ["coffin urn coffin _ coffin urn coffin"], "low": "bpillar bones bpillar", "side": "urn", "heap": "urn urn bones", "door": "lantern", "big": "big-mausoleum"},
		{"wild": 1, "rows": ["opengrave tomb opengrave _ cross deadtree"], "low": "bones rocks", "side": "deadtree", "heap": "deadtree deadtree rocks", "door": "lantern"}],
	"swamp": [
		{"rows": ["totem mush totem _ totem mush totem"], "low": "cattails lily cattails", "side": "cattails", "heap": "deadtree bush mush", "door": "torch-green", "big": "big-tree"},
		{"wild": 1, "rows": ["deadtree bush cattails _ log mush"], "low": "lily cattails lily", "side": "bush", "heap": "deadtree log cattails", "door": "torch-green", "big": "big-tree"},
		{"wild": 1, "rows": ["tomb tomb _ bones tomb"], "low": "cattails bones", "side": "tomb", "heap": "deadtree tomb bush", "door": "torch-green"}],
	"desert": [
		{"rows": ["obelisk urn obelisk _ obelisk urn obelisk"], "low": "bpillar _ bpillar", "side": "pillar", "heap": "urn urn", "door": "sunidol", "big": "big-arch"},
		{"rows": ["sarcoph urn sarcoph _ sarcoph urn sarcoph"], "low": "urn bones urn", "side": "obelisk", "heap": "urn urn bones", "door": "torch-fire", "big": "big-arch"},
		{"wild": 1, "rows": ["palm cactus palm _ cactus"], "low": "ribs bones", "side": "cactus", "heap": "palm palm cactus", "door": "torch-fire"}],
	"ice": [
		{"rows": ["statue ice statue _ statue ice statue"], "low": "iceblock _ iceblock", "side": "statue", "heap": "ice iceblock snow", "door": "brazier", "big": "big-spire"},
		{"rows": ["frozen ice frozen _ frozen ice frozen"], "low": "snow bones snow", "side": "frozen", "heap": "iceblock iceblock ice", "door": "brazier"},
		{"wild": 1, "rows": ["deadtree snow deadtree _ snow crystal", "snowman snow _ deadtree snow"], "low": "snow ice snow", "side": "crystal", "heap": "deadtree snow ice", "door": "brazier", "big": "big-spire"}],
	"library": [
		{"rows": ["table chair _ desk chair", "globe bookpile scrolls _ desk chair"], "low": "chair table chair", "side": "candelabra", "heap": "bookpile bookpile scrolls", "door": "candelabra", "big": "big-orrery"},
		{"rows": ["pedestal scrolls pedestal _ pedestal scrolls pedestal"], "low": "bookpile _ bookpile", "side": "pedestal", "heap": "bookpile scrolls bookpile", "door": "candelabra", "big": "big-orrery"},
		{"rows": ["statue urn statue _ statue urn statue"], "low": "chair bookpile chair", "side": "statue", "heap": "urn urn scrolls", "door": "candelabra"}],
	"lava": [
		{"rows": ["brazier altar brazier"], "low": "bones _ bones", "side": "pillar", "heap": "obsidian obsidian rock", "door": "brazier", "big": "big-volcano"},
		{"rows": ["idol statue idol _ idol statue idol"], "low": "rock obsidian rock", "side": "statue", "heap": "rock obsidian bones", "door": "brazier"},
		{"wild": 1, "rows": ["vent rock magma _ obsidian vent"], "low": "obsidian magma rock", "side": "obsidian", "heap": "obsidian rock vent", "door": "brazier", "big": "big-volcano"}],
	"tech": [
		{"rows": ["rack rack cell rack rack"], "low": "cable pipe cable", "side": "generator", "heap": "crate crate cable", "door": "holo", "big": "big-reactor"},
		{"rows": ["terminal cell terminal _ cell robot", "cell cell cell _ terminal"], "low": "terminal _ terminal", "side": "cell", "heap": "crate cable pipe", "door": "holo"},
		{"rows": ["generator pipe generator _ generator pipe generator"], "low": "pipe crate pipe", "side": "pillar", "heap": "crate crate crate", "door": "holo", "big": "big-reactor"}],
	"fungal": [
		{"wild": 1, "rows": ["giantshroom mush mush2 _ sprouts giantshroom"], "low": "sprouts mush sprouts", "side": "giantshroom", "heap": "giantshroom mush mush2", "door": "torch-magenta", "big": "big-shroomtree"},
		{"wild": 1, "rows": ["log mush log _ bones mush2"], "low": "mush2 log", "side": "mush", "heap": "log bush mush2", "door": "torch-magenta"},
		{"wild": 1, "rows": ["rock sprouts rocks _ sprouts bush"], "low": "rocks bones sprouts", "side": "sprouts", "heap": "rock rocks bush", "door": "torch-magenta", "big": "big-shroomtree"}],
	"hoard": [
		{"rows": ["gold coins gold _ jewels coins gold"], "low": "coins urn coins", "side": "armor", "heap": "gold coins jewels", "door": "candelabra", "big": "big-skull"},
		{"rows": ["statue armor statue _ statue armor statue"], "low": "urn _ urn", "side": "pillar", "heap": "urn urn coins", "door": "candelabra"},
		{"wild": 1, "rows": ["egg gold egg _ bones rock"], "low": "bones coins bones", "side": "rock", "heap": "rock bones gold", "door": "torch-fire", "big": "big-skull"}],
	"sunken": [
		{"wild": 1, "rows": ["coral seaweed coral _ shell seaweed"], "low": "shell fish seaweed", "side": "seaweed", "heap": "coral coral rock", "door": "torch-cyan"},
		{"rows": ["anchor urn urn _ anchor urn", "urn shell urn _ fish"], "low": "rock fish", "side": "anchor", "heap": "urn urn rock", "door": "torch-cyan", "big": "big-mast"},
		{"rows": ["statue bpillar statue _ statue bpillar statue"], "low": "bpillar seaweed bpillar", "side": "statue", "heap": "coral shell rock", "door": "torch-cyan"}],
	"void": [
		{"rows": ["orb shard orb _ orb shard orb"], "low": "rocks _ rocks", "side": "pillar", "heap": "shard rock rocks", "door": "brazier", "big": "big-ring"},
		{"rows": ["statue eye statue _ statue eye statue"], "low": "bones _ bones", "side": "eye", "heap": "rock rocks bones", "door": "brazier"},
		{"wild": 1, "rows": ["rock shard rocks _ rift rock"], "low": "rift rocks", "side": "shard", "heap": "rock rock shard", "door": "brazier", "big": "big-ring"}],
}


## [sprite, where] of everything a scene puts in a room with these doors.
static func furnish(random: RandomNumberGenerator, biome: Dictionary, doors: Array) -> Array:
	var place: String = biome["id"]
	if not SCENES.has(place) or biome["props"] == "":
		return []
	var scene: Dictionary = SCENES[place][random.randi() % SCENES[place].size()]
	var loose := 3.0 if scene.has("wild") else 0.0
	var result := []
	var put := func(word: String, at: Vector2) -> void:
		var id := sprite(place, word)
		if id != "":
			result.append([id, (at + Vector2(random.randf_range(-loose, loose), random.randf_range(-loose, loose) * 0.7)).round()])
	var size := Room.SIZE
	# The back wall: the halves are alike or two parts of one thing, and change sides from room to room.
	var rows: Array = scene["rows"].duplicate()
	if rows.size() > 1 and random.randf() < 0.5:
		rows.reverse()
	for half in 2:
		_row(put, rows[half % rows.size()], Vector2(118 if half == 0 else size.x - 118, 30), half == 1)
	# Below, one side or both.
	var low := random.randi() % 3
	for half in 2:
		if low == 2 or low == half:
			_row(put, scene["low"], Vector2(118 if half == 0 else size.x - 118, size.y - 20), half == 1)
	# A pair at the sides, across from each other; higher or lower than the door between.
	var high := random.randf() < 0.5
	for x: float in [26.0, size.x - 26]:
		put.call(scene["side"], Vector2(x, 84.0 if high else 214.0))
	# A heap in one corner, in the half the side things have left.
	var east := random.randf() < 0.5
	var heap := String(scene["heap"]).split(" ")
	var corner := Vector2(size.x - 30 if east else 30.0, size.y - 34 if high else 62.0)
	for i in heap.size():
		put.call(heap[i], corner + [Vector2.ZERO, Vector2(-16 if east else 16, 3), Vector2(-3 if east else 3, 14 if high else 15)][i])
	# Lights on both sides of every door.
	for way: Vector2i in doors:
		var at := size / 2 + Vector2(way) * (size / 2 - Vector2(26, 30 if way.y < 0 else 20))
		for side: float in [-1.0, 1.0]:
			result.append([sprite(place, scene["door"]), at + (Vector2(side * 28, 0) if way.x == 0 else Vector2(0, side * 30 - 2))])
	if scene.has("big"):
		if not Vector2i.UP in doors:
			result.append([sprite(place, scene["big"]), Vector2(size.x / 2, 40)])
			for side: float in [-1.0, 1.0]:
				result.append([sprite(place, scene["door"]), Vector2(size.x / 2 + side * 30, 34)])
		else:
			for side: int in [-1, 1]:
				if not Vector2i(side, 0) in doors:
					result.append([sprite(place, scene["big"]), Vector2(size.x / 2 + side * (size.x / 2 - 36), 148)])
					break
	return result


static func _row(put: Callable, words: String, centre: Vector2, mirrored: bool) -> void:
	var list := Array(words.split(" "))
	if mirrored:
		list.reverse()
	for i in list.size():
		if list[i] != "_":
			put.call(list[i], centre + Vector2((i - (list.size() - 1) / 2.0) * STEP, 0))


## The picture a word means in a place.
static func sprite(place: String, word: String) -> String:
	for start: String in [place + "-prop-", place + "-u-", place + "-", "uni-prop-", "pr-", ""]:
		if SpriteLibrary.has(start + word):
			return start + word
	return ""
