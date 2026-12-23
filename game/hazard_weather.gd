extends Node2D
## The trouble of a biome, in the rooms that have it: it changes how the fight
## is fought, not only how it looks.

## event -> what the hero is told
const WORDS := {"dark": "Darkness: you see only what is near", "fog": "Thick fog: shots fall short",
	"ice": "Slick ground", "wind": "Gale: it pushes all that flies", "fall": "The ceiling is coming down"}
## What falls, by biome; the name is used when it takes a life.
const FALLING := {"cave": "Falling rock", "mines": "A rockfall", "swamp": "Spore cloud", "lava": "Falling embers", "hoard": "Falling gold"}
const FALL_STEP := 1.6
const WIND_TURN := 5.0

var run: Node
var kind := ""
var _wait := 0.0
var _age := 0.0
var _way := Vector2.RIGHT
var _veil: Texture2D


func begin(event: String) -> void:
	kind = event
	_age = 0.0
	_wait = 1.0 if kind == "fall" else WIND_TURN
	_way = Vector2.RIGHT if run.random.randf() < 0.5 else Vector2.LEFT
	z_index = 15
	if kind in ["dark", "fog"]:
		var gradient := Gradient.new()
		var tone := Color(0.02, 0.01, 0.05) if kind == "dark" else Color(0.66, 0.72, 0.8)
		var deep := 0.96 if kind == "dark" else 0.62
		var edges := [0.08, 0.13, 0.19] if kind == "dark" else [0.13, 0.19, 0.27]
		gradient.offsets = PackedFloat32Array([0.0, edges[0], edges[1], edges[2], 1.0])
		gradient.colors = PackedColorArray([Color(tone, 0.0), Color(tone, 0.0), Color(tone, deep * 0.6), Color(tone, deep), Color(tone, deep)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 256
		texture.height = 256
		_veil = texture
	run.toast(WORDS[kind])
	queue_redraw()


func stop() -> void:
	kind = ""
	queue_redraw()


func step(delta: float) -> void:
	if kind == "":
		return
	_age += delta
	var hero: Node2D = run.hero()
	match kind:
		"ice":
			hero._icy = 0.2
		"wind":
			_wait -= delta
			if _wait <= 0:
				_wait = WIND_TURN
				_way = _way.rotated(PI / 2 * (1.0 if run.random.randf() < 0.5 else -1.0))
			hero.drag += _way * 32.0
			for shot: Node2D in run._shots + run._enemy_shots:
				shot.velocity += _way * 110.0 * delta
		"fog":
			for shot: Node2D in run._shots + run._enemy_shots:
				if not shot.has_meta(&"fogged"):
					shot.set_meta(&"fogged", true)
					shot.life *= 0.45
		"fall":
			_wait -= delta
			if _wait <= 0 and run.fighting():
				_wait = FALL_STEP
				var where: Vector2 = hero.position + Vector2.from_angle(run.random.randf() * TAU) * run.random.randf_range(0.0, 40.0)
				run.add_tell({"kind": "circle", "position": where, "radius": 22.0, "fill": 1.0,
					"damage": 6.0 + 3.0 * run.floor_number, "by": FALLING.get(run.biome["id"], "Falling rock")})
	queue_redraw()


func _draw() -> void:
	if kind in ["dark", "fog"]:
		var centre: Vector2 = run.hero().position + Vector2(0, -12)
		draw_texture_rect(_veil, Rect2(centre - Vector2(500, 500), Vector2(1000, 1000)), false)
	elif kind == "wind":
		var size: Vector2 = run._room.SIZE
		for i in 26:
			var at := Vector2(i * 97 % int(size.x), i * 53 % int(size.y)) + _way * _age * (170.0 + i * 5)
			at = Vector2(fposmod(at.x, size.x), fposmod(at.y, size.y))
			draw_line(at, at - _way * (10 + i % 8), Color(1, 1, 1, 0.5), 1.0)
