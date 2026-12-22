extends RefCounted
## What a boss's blow looks like when a warning on the floor strikes: each boss
## has its burst, the pieces thrown over the area and the sweep of its swing.
## Stand-ins built from the effects of the pack until each boss has its own art.

## id -> [burst, piece, sweep]
const STYLES := {
	"bear": ["fx-earth-nova", "fx-dust", "fx-claws"],
	"mammoth": ["fx-ice-nova", "fx-ice-hit", "fx-claws"],
	"iceq": ["fx-ice-nova", "fx-ice-hit", "fx-slash-ice"],
	"dragon": ["fx-fire-nova", "fx-expl-16", "fx-slash-fire"],
	"hydra": ["fx-poison-nova", "fx-poison-hit", "fx-claws"],
	"pharaoh": ["fx-holy-nova", "fx-earth-hit", "fx-slash"],
	"scarab": ["fx-earth-nova", "fx-earth-hit", "fx-claws"],
	"mech": ["fx-plasma-nova", "fx-sparks", "fx-slash"],
	"ent": ["fx-nature-nova", "fx-spikes", "fx-claws"],
	"archivist": ["fx-arcane-nova", "fx-arcane-hit", "fx-slash-arcane"],
	"skking": ["fx-holy-nova", "fx-spikes", "fx-slash"],
	"reaper": ["fx-shadow-nova", "fx-shadow-hit", "fx-slash-shadow"],
	"myc": ["fx-nature-nova", "fx-poison-hit", "fx-claws"],
	"golem": ["fx-earth-nova", "fx-spikes", "fx-claws"],
	"hoarddr": ["fx-holy-nova", "fx-expl-16", "fx-slash-fire"],
	"kraken": ["fx-water-nova", "fx-water-hit", "fx-slash-ice"],
	"beholder": ["fx-void-nova", "fx-void-hit", "fx-slash-shadow"],
	"lich": ["fx-ice-nova", "boss-lich-spike", "fx-slash-ice"],
	"slime": ["fx-nature-nova", "fx-nature-hit", "fx-claws"],
	"knight": ["fx-holy-nova", "fx-wall-slam", "fx-slash"],
}
## Minibosses wear the style of their home: biome -> boss.
const HOMES := {"cave": "bear", "dungeon": "knight", "garden": "ent", "mines": "golem", "graveyard": "reaper",
	"swamp": "hydra", "desert": "scarab", "ice": "iceq", "library": "archivist", "lava": "dragon", "tech": "mech",
	"fungal": "myc", "hoard": "hoarddr", "sunken": "kraken", "void": "beholder"}
const PIECE_GAP := 26.0


static func style_of(id: String) -> String:
	return HOMES.get(id.trim_prefix("mini-"), id) if id.begins_with("mini-") else id


static func show(run: Node, shape: Node2D) -> void:
	var style: Array = STYLES.get(shape.style, [])
	if style.is_empty():
		return
	var at: Vector2 = shape.position
	match shape.kind:
		"circle":
			_put(run, style[0], at, shape.radius * 2.0)
			var count := clampi(int(shape.radius / 8.0), 3, 8)
			for i in count:
				_put(run, style[1], at + Vector2.from_angle(TAU * i / count) * shape.radius * 0.6)
		"cone":
			var sweep := _put(run, style[2], at + shape.direction * shape.radius * 0.55, shape.radius * 0.8)
			sweep.rotation = shape.direction.angle()
			for ring: float in [0.45, 0.8]:
				for i in 3:
					_put(run, style[1], at + shape.direction.rotated((i - 1) * shape.half * 0.65) * shape.radius * ring)
		"line":
			var along := PIECE_GAP * 0.5
			while along < shape.length:
				var point: Vector2 = at + shape.direction * along
				if run._room.inner().has_point(point):
					_put(run, style[1], point)
				along += PIECE_GAP
		"ring":
			var middle: float = (shape.radius + shape.inner) / 2.0
			var count := clampi(int(TAU * middle / PIECE_GAP), 6, 24)
			for i in count:
				var point: Vector2 = at + Vector2.from_angle(TAU * i / count) * middle
				if run._room.inner().has_point(point):
					_put(run, style[1], point)


## One effect, stretched to a width when one is given.
static func _put(run: Node, sprite: String, where: Vector2, width := 0.0) -> AnimatedSprite2D:
	var node: AnimatedSprite2D = run.effect(sprite, where)
	if width > 0:
		node.scale = Vector2.ONE * maxf(width / node.sprite_frames.get_frame_texture(&"idle", 0).get_width(), 1.0)
	return node
