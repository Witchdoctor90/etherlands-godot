extends ColorRect
## The turn of the seraph (intro-3f-turn): eight drawn frames played as one unbroken change.
## Give it the frames, let it cover the picture, call seek() with the seconds since the page opened.
##   var turn := StoryTurn.new()
##   turn.setup(range(8).map(func(i: int) -> Texture2D: return SpriteLibrary.frame("intro-3f-turn", i)))
##   turn.seek(seconds)

## The seraph is whole and only breathes from here on; the page may turn after LENGTH.
const SETTLED := 3.65
const LENGTH := 5.0
## The burst: when to flash, shake and sound.
const HIT := 2.35

## From, to, frame before, frame after, sweep, its start, width of the front, sparks.
const STEPS: Array[Array] = [
	[0.30, 0.90, 0, 1, 2, 0.0, 0.50, 0.0],
	[0.90, 1.45, 1, 2, 1, 0.42, 0.10, 0.5],
	[1.45, 2.00, 2, 3, 1, 0.42, 0.10, 0.5],
	[2.00, 2.30, 3, 4, 2, 0.0, 0.25, 0.3],
	[2.38, 2.42, 4, 5, 0, 0.0, 0.10, 0.0],
	[2.72, 3.12, 5, 6, 2, 0.0, 0.18, 0.5],
	[3.10, 3.65, 6, 7, 2, 0.0, 0.15, 0.5],
]
## Second, value: straight lines between them.
const GLOW: Array[Vector2] = [Vector2(0.5, 0), Vector2(0.9, 16), Vector2(1.45, 26), Vector2(2.0, 48),
	Vector2(2.25, 120), Vector2(2.36, 330), Vector2(2.46, 330), Vector2(2.75, 120), Vector2(3.05, 0)]
const CORE: Array[Vector2] = [Vector2(1.0, 0.1), Vector2(2.0, 0.3), Vector2(2.36, 0.62), Vector2(2.46, 0.55), Vector2(3.05, 0.0)]
const GATHER: Array[Vector2] = [Vector2(0.2, 0), Vector2(0.9, 0.7), Vector2(2.1, 1.0), Vector2(2.35, 0), Vector2(3.6, 0), Vector2(4.2, 0.2)]
## Height of the figure: of the angel while it rises, then of the eye.
const RISE: Array[Vector2] = [Vector2(0.0, 0), Vector2(0.4, -1), Vector2(0.9, -7), Vector2(1.45, -14), Vector2(2.0, -21), Vector2(2.4, -28)]
const EYE: Array[Vector2] = [Vector2(2.4, 239), Vector2(2.75, 234), Vector2(3.12, 223), Vector2(3.65, 217)]
const HEART: Array[Vector2] = [Vector2(0.0, 210), Vector2(1.6, 205), Vector2(2.1, 232), Vector2(2.4, 240), Vector2(2.75, 234), Vector2(3.2, 222), Vector2(3.65, 217)]
## Where each drawn frame has them.
const DRAWN: Array[float] = [0, -7, -14, -21, -28, 237, 224, 217]

var _frames: Array = []


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://game/story_turn.gdshader")
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(frames: Array) -> void:
	_frames = frames
	var first: HiTexture = frames[0]
	material.set_shader_parameter("art", first.source.size)
	seek(0.0)


func seek(time: float) -> void:
	var step := STEPS[0]
	for other in STEPS:
		if time >= other[0]:
			step = other
	_show("a", step[2], time)
	_show("b", step[3], time)
	material.set_shader_parameter("progress", clampf((time - step[0]) / (step[1] - step[0]), 0.0, 1.0))
	material.set_shader_parameter("sweep", step[4])
	material.set_shader_parameter("start", step[5])
	material.set_shader_parameter("band", step[6])
	material.set_shader_parameter("spark", step[7])
	material.set_shader_parameter("heart", Vector2(484, _at(HEART, time)))
	material.set_shader_parameter("glow", _at(GLOW, time))
	material.set_shader_parameter("core", _at(CORE, time))
	material.set_shader_parameter("gather", _at(GATHER, time))
	material.set_shader_parameter("clock", time)


func _show(side: String, index: int, time: float) -> void:
	var picture: HiTexture = _frames[index]
	material.set_shader_parameter("sheet_" + side, picture.sheet)
	material.set_shader_parameter("from_" + side, picture.source.position)
	var height := _at(RISE if index < 5 else EYE, time) - DRAWN[index]
	if time > SETTLED:
		height += 4.8 * sin((time - SETTLED) * TAU / 2.8)
	material.set_shader_parameter("slide_" + side, Vector2(0, height))


static func _at(track: Array[Vector2], time: float) -> float:
	for i in range(1, track.size()):
		if time < track[i].x:
			return lerpf(track[i - 1].y, track[i].y, clampf(inverse_lerp(track[i - 1].x, track[i].x, time), 0.0, 1.0))
	return track[-1].y
