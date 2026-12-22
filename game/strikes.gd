extends RefCounted
## What a boss's blow looks like when a warning on the floor strikes: each boss
## has its burst, the shards that break out of the ground and, for a cone, the
## sweep of its swing.

const BOSSES: Array[String] = ["bear", "mammoth", "iceq", "dragon", "hydra", "pharaoh", "scarab", "mech", "ent", "archivist",
	"skking", "reaper", "myc", "golem", "hoarddr", "kraken", "beholder", "lich", "slime", "knight"]
## The lich has raised its own spikes from the start.
const OWN_SHARD := {"lich": "boss-lich-spike"}
## Sweeps of the bosses that have no swing of their own drawn.
const SWEEPS := {"mammoth": "fx-claws", "iceq": "fx-slash-ice", "dragon": "fx-slash-fire", "pharaoh": "fx-slash", "scarab": "fx-claws",
	"mech": "fx-slash", "ent": "fx-claws", "archivist": "fx-slash-arcane", "skking": "fx-slash", "myc": "fx-claws", "golem": "fx-claws",
	"hoarddr": "fx-slash-fire", "kraken": "fx-slash-ice", "beholder": "fx-slash-shadow", "lich": "fx-slash-ice", "slime": "fx-claws",
	"knight": "fx-slash"}
## Minibosses wear the style of their home: biome -> boss.
const HOMES := {"cave": "bear", "dungeon": "knight", "garden": "ent", "mines": "golem", "graveyard": "reaper",
	"swamp": "hydra", "desert": "scarab", "ice": "iceq", "library": "archivist", "lava": "dragon", "tech": "mech",
	"fungal": "myc", "hoard": "hoarddr", "sunken": "kraken", "void": "beholder"}
const PIECE_GAP := 26.0


static func style_of(id: String) -> String:
	return HOMES.get(id.trim_prefix("mini-"), id) if id.begins_with("mini-") else id


## [burst, shard, sweep] of a boss; empty for a plain blow.
static func look(id: String) -> Array:
	if not id in BOSSES:
		return []
	var sweep := "boss-%s-swipe" % id
	return ["boss-%s-strike" % id, OWN_SHARD.get(id, "boss-%s-shard" % id), sweep if SpriteLibrary.has(sweep) else SWEEPS[id]]


static func show(run: Node, shape: Node2D) -> void:
	var style := look(shape.style)
	if style.is_empty():
		return
	var at: Vector2 = shape.position
	match shape.kind:
		"circle":
			_put(run, style[0], at, shape.radius * 2.0)
			var count := clampi(int(shape.radius / 8.0), 3, 8)
			for i in count:
				_shard(run, style[1], at + Vector2.from_angle(TAU * i / count) * shape.radius * 0.6)
		"cone":
			# The drawn sweeps are wide pictures already, the small ones are stretched.
			var sweep := _put(run, style[2], at + shape.direction * shape.radius * 0.55, shape.radius * (1.3 if style[2].ends_with("swipe") else 0.8))
			sweep.rotation = shape.direction.angle()
			for ring: float in [0.45, 0.8]:
				for i in 3:
					_shard(run, style[1], at + shape.direction.rotated((i - 1) * shape.half * 0.65) * shape.radius * ring)
		"line":
			var along := PIECE_GAP * 0.5
			while along < shape.length:
				var point: Vector2 = at + shape.direction * along
				if run._room.inner().has_point(point):
					_shard(run, style[1], point)
				along += PIECE_GAP
		"ring":
			var middle: float = (shape.radius + shape.inner) / 2.0
			var count := clampi(int(TAU * middle / PIECE_GAP), 6, 24)
			for i in count:
				var point: Vector2 = at + Vector2.from_angle(TAU * i / count) * middle
				if run._room.inner().has_point(point):
					_shard(run, style[1], point)


## A shard stands on the spot it breaks out of.
static func _shard(run: Node, sprite: String, where: Vector2) -> void:
	_put(run, sprite, where + Vector2(0, -12))


## One effect, stretched to a width when one is given.
static func _put(run: Node, sprite: String, where: Vector2, width := 0.0) -> AnimatedSprite2D:
	var node: AnimatedSprite2D = run.effect(sprite, where)
	if width > 0:
		node.scale = Vector2.ONE * maxf(width / node.sprite_frames.get_frame_texture(&"idle", 0).get_width(), 1.0)
	return node
