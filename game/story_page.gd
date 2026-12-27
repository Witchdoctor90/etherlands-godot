extends Node2D
## One page of the story: a picture that moves the way its data says, seen by a slow camera,
## with sprites standing on it.

## Pictures are this large in the world, however dense they are drawn.
const SIZE := Vector2(480, 270)
const Turn := preload("res://game/story_turn.gd")
const Change := preload("res://game/story_change.gd")
const FLARE := preload("res://game/story_turn.gdshader")
const MELT := preload("res://game/story_melt.gdshader")
const CALM := preload("res://game/story_calm.gdshader")
## The blast: its frames until it is spent, and then the dust and the shards without its rings.
const BLAST_FPS := 8.0
const BLAST_LAST := 3
const DUST_FPS := 6.0

## "into": light swells out of one picture and leaves another behind. Seconds from "flare", radius of the light.
const SWELL: Array[Vector2] = [Vector2(-1.0, 0), Vector2(-0.3, 80), Vector2(0.0, 130), Vector2(0.4, 330), Vector2(0.7, 300), Vector2(1.5, 0)]
const SPREAD := 0.8

var data: Dictionary
## How long the page stays, for the camera.
var length := 3.5
## 0..1: how far the eye has gone into the picture, through the gate in its middle.
var dive := 0.0
const GATE := Vector3(0.5, 0.44, 5.0)
var _time := 0.0
var _picture := Sprite2D.new()
## Covers the picture where a shader makes one frame out of several.
var _screen: ColorRect
var _actors: Array = []
var _changes: Array = []


## Everything a page draws, to be read ahead.
static func sprites(of: Dictionary) -> Array:
	var all: Array = [of["art"]]
	if of.has("into"):
		all.append(of["into"])
	for layer: Dictionary in of.get("layers", []):
		all.append_array(layer.get("change", [layer.get("sprite")]))
	return all


func _ready() -> void:
	_picture.centered = false
	_picture.texture = SpriteLibrary.frame(data["art"], _range()[0])
	_picture.scale = SIZE / _picture.texture.get_size()
	add_child(_picture)
	var play: String = data.get("play", "loop")
	if play == "turn":
		_screen = Turn.new()
		_screen.size = SIZE
		_screen.setup(range(8).map(func(i: int) -> Texture2D: return SpriteLibrary.frame(data["art"], i)))
	elif play == "burst" or data.get("blend", false) or data.has("into"):
		_screen = ColorRect.new()
		_screen.size = SIZE
		_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen.material = ShaderMaterial.new()
		_screen.material.shader = CALM if play == "burst" else FLARE if data.has("into") else MELT
		_screen.material.set_shader_parameter("art", (_picture.texture as HiTexture).source.size)
	if _screen:
		add_child(_screen)
	for layer: Dictionary in data.get("layers", []):
		if layer.has("change"):
			var change := Change.new()
			change.setup(layer)
			add_child(change)
			_changes.append(change)
			continue
		var actor := Sprite2D.new()
		actor.scale = Vector2.ONE * float(layer.get("scale", 1.0))
		actor.flip_h = layer.get("flip", false)
		var dark := 1.0 - float(layer.get("dark", 0.0))
		actor.self_modulate = (Change.PINK if layer.get("pink", false) else Color.WHITE) * Color(dark, dark, dark)
		add_child(actor)
		_actors.append([actor, layer])
	_step()


func _range() -> Array:
	var last := int(SpriteLibrary.entry(data["art"])["frames"]) - 1
	var asked: Array = data.get("frames", [0, last])
	return [int(asked[0]), mini(int(asked[1]), last)]


## Which frame of a strip is on show, with the part of the way to the next one.
static func moment(play: String, first: int, last: int, step: float) -> float:
	var count := last - first + 1
	match play:
		"still":
			return first
		"once":
			return minf(first + step, last)
		"pingpong":
			return first + pingpong(step, count - 1) if count > 1 else float(first)
	return first + fmod(step, count)


func _step() -> void:
	_move_picture()
	_move_actors()


func _move_picture() -> void:
	if data.has("into"):
		_flare(float(data["flare"]))
		return
	var frames := _range()
	match data.get("play", "loop"):
		"turn":
			_screen.seek(_time)
			return
		"burst":
			_burst(frames[1] + 1)
			return
	var fps := float(data.get("fps", SpriteLibrary.entry(data["art"])["fps"]))
	var at := moment(data.get("play", "loop"), frames[0], frames[1], _time * fps)
	var index := int(at)
	_picture.texture = SpriteLibrary.frame(data["art"], index)
	if _screen:
		var next := index + 1 if index < frames[1] else int(frames[0]) if data.get("play", "loop") == "loop" else index
		_feed("a", index)
		_feed("b", next)
		_screen.material.set_shader_parameter("progress", at - index)


func _burst(count: int) -> void:
	var spent := BLAST_LAST / BLAST_FPS + 0.6
	var now := mini(int(_time * BLAST_FPS), BLAST_LAST) if _time < spent else (BLAST_LAST + int((_time - spent) * DUST_FPS)) % count
	_screen.material.set_shader_parameter("sheet", (SpriteLibrary.frame(data["art"], now) as HiTexture).sheet)
	for side: Array in [["before", -1], ["now", 0], ["after", 1]]:
		var frame := SpriteLibrary.frame(data["art"], posmod(now + side[1], count)) as HiTexture
		_screen.material.set_shader_parameter("from_" + side[0], frame.source.position)
	_screen.material.set_shader_parameter("calm", smoothstep(0.5, spent, _time))


## Both pictures loop; between them the new one spreads over the old one from under the light.
func _flare(at: float) -> void:
	var since := _time - at
	var art: String = data["into"] if since >= SPREAD else data["art"]
	var step := _time * float(data.get("fps", 5))
	var spreads := since >= 0.0 and since < SPREAD
	var next: String = data["into"] if spreads else art
	_feed("a", int(step) % int(SpriteLibrary.entry(art)["frames"]), art)
	_feed("b", (int(step) + (0 if spreads else 1)) % int(SpriteLibrary.entry(next)["frames"]), next)
	var spots: Array = data["light"]
	var spot := Vector2(spots[0][0], spots[0][1]).lerp(Vector2(spots[1][0], spots[1][1]), smoothstep(SPREAD * 0.5, SPREAD * 1.6, since))
	_screen.material.set_shader_parameter("progress", since / SPREAD if spreads else fmod(step, 1.0))
	_screen.material.set_shader_parameter("sweep", 2 if spreads else 0)
	_screen.material.set_shader_parameter("field", 1000.0)
	_screen.material.set_shader_parameter("band", 0.16)
	_screen.material.set_shader_parameter("spark", 0.35 if spreads else 0.0)
	_screen.material.set_shader_parameter("heart", spot * Vector2(960, 540))
	_screen.material.set_shader_parameter("glow", Turn._at(SWELL, since))
	_screen.material.set_shader_parameter("core", 0.4)
	_screen.material.set_shader_parameter("gather", 1.0 if since > -1.2 and since < 0.0 else 0.0)
	_screen.material.set_shader_parameter("clock", _time)


func _feed(side: String, index: int, art: String = data["art"]) -> void:
	var frame := SpriteLibrary.frame(art, index) as HiTexture
	_screen.material.set_shader_parameter("sheet_" + side, frame.sheet)
	_screen.material.set_shader_parameter("from_" + side, frame.source.position)


func _move_actors() -> void:
	for change: Node in _changes:
		change.step(_time, SIZE)
	for entry: Array in _actors:
		var actor: Sprite2D = entry[0]
		var layer: Dictionary = entry[1]
		var sheet := SpriteLibrary.entry(layer["sprite"])
		var from := float(layer.get("in", 0.0))
		var since := maxf(_time - from, 0.0)
		var frame := int(moment(layer.get("play", "loop"), 0, int(layer.get("last", sheet["frames"] - 1)), since * maxf(float(layer.get("fps", sheet["fps"])), 1.0)))
		actor.texture = SpriteLibrary.frame(layer["sprite"], frame)
		# "at" is the middle of the lower edge of its canvas.
		actor.offset = Vector2(0, -float(sheet["height"]) / 2.0)
		var place := Vector2(layer["at"][0], layer["at"][1])
		if layer.has("to"):
			place = place.lerp(Vector2(layer["to"][0], layer["to"][1]), clampf(since / maxf(float(layer.get("by", length)) - from, 0.1), 0.0, 1.0))
		actor.position = place * SIZE
		# The one who comes covers the one who goes, so nobody blinks; "cut" is the same figure in another pose.
		var soft := 0.0001 if layer.get("cut", false) else 0.3
		var seen := 1.0 if from <= 0.0 else clampf(since / soft, 0.0, 1.0)
		if layer.has("out"):
			seen *= clampf(1.0 - (_time - float(layer["out"])) / soft, 0.0, 1.0)
		actor.self_modulate.a = seen


## Puts the page into its place on the screen; a page on its way out no longer moves.
func place(area: Vector2, push: Vector2, time: float) -> void:
	if time >= 0.0:
		_time = time
		_step()
	var views: Array = data.get("camera", [[0.5, 0.5, 1.0]])
	var way := smoothstep(0.0, 1.0, clampf(_time / length, 0.0, 1.0))
	var from: Array = views[0]
	var to: Array = views[-1]
	var zoom := lerpf(from[2], to[2], way)
	var centre := Vector2(lerpf(from[0], to[0], way), lerpf(from[1], to[1], way))
	zoom = lerpf(zoom, GATE.z, dive)
	centre = centre.lerp(Vector2(GATE.x, GATE.y), minf(dive * 3.0, 1.0))
	# The edge of the picture never comes into view.
	var half := 0.5 / zoom
	centre = centre.clamp(Vector2(half, half), Vector2(1.0 - half, 1.0 - half))
	var fit := area.x / SIZE.x
	scale = Vector2.ONE * fit * zoom
	position = area / 2.0 - centre * SIZE * scale + push
