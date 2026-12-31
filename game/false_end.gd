extends CanvasLayer
## The victory that is none. The app shows the very screen of a true victory; this lies over it and
## waits. Then the letters slip, the glass cracks, and he climbs out of it, larger than the screen.
## Nothing here counts, pays or saves: game/app.gd only lends the screen.

signal over

const Meta := preload("res://game/meta.gd")
const View := preload("res://ui/design_view.gd")
const DESIGN := Vector2(844, 390)
const INK := Color("0b0816")
const BONE := Color("f3dcb0")
const PINK := Color("ff4fc0")
## How long the screen is left in peace, the first time and when it is known.
const PEACE := 4.2
const PEACE_KNOWN := 1.7
## Moments since it went wrong.
const CRACK := 1.15
const PEEK := 0.75
const PEEK_LONG := 1.6
const GLASS := 2.45
const CLAWS: Array[float] = [2.55, 2.85, 3.1]
const TEAR := 3.35
const ARMS := 3.55
const CLIMB := 3.95
const FULL := 5.55
const SMASH := 6.05
const END := 6.75
## Where the hands come through: [place on the screen, size, mirrored, turned].
const HANDS: Array = [[Vector2(0.2, 0.3), 1.25, false, 0.25], [Vector2(0.81, 0.27), 1.4, true, -0.3], [Vector2(0.24, 0.8), 1.5, false, -0.45]]
const SHARDS := Vector2i(11, 7)
## What the words of the screen turn into: the first time, and for someone who has seen it.
const TURNED := {"5 / 5": "5 / 6", "The crypt falls silent": "He is not", "Continue": "Stay"}
const TURNED_KNOWN: Array = [["RUN AGAIN", "You know the next part", "Must I?"], ["REST IN PLACE", "Here lies the screen", "Lie down"],
	["RUN COMPLETE LY", "The crypt falls. Silent.", "Dis continue"]]
const TITLE := "RUN COMPLETE"

var app: Node
var known := false
## Seconds since the screen came up, and since it went wrong.
var age := 0.0
var wrong := -1.0
var _pace := 1.0
var _stage := Control.new()
var _letters: Array = []
var _fresh: Object
var _glass: Texture2D
## Pieces of the picture of the screen: [corners, middle, way, turn, moment it lets go].
var _shards: Array = []
var _shake := 0.0
var _power := 0.0
var _done := {}
var _ended := false


func _ready() -> void:
	layer = 15
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The button under it stays a button.
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	SpriteLibrary.warm(["bg-ui-cracks", "fx-final-fakewin-peek", "fx-final-fakewin-peek-hands", "fx-ui-hand-tell", "fx-ui-hand-hit", "fx-ui-hand-hold",
		"room-dim-portal-in", "bg-ui-void", "bg-ui-guard-idle", "bg-ui-guard-hit", "fx-hands-wall", "bg-rift-glitch"])
	if known:
		_swap(TURNED_KNOWN.pick_random())


## The Continue button, or a tap: it goes wrong now. Someone who has seen it may cut it short.
func press() -> void:
	if wrong < 0:
		_go_wrong()
	elif known and wrong < SMASH - 0.5:
		_break_glass()
		wrong = SMASH - 0.5


func _go_wrong() -> void:
	wrong = GLASS - 0.35 if known else 0.0
	_pace = 1.2 if known else 1.0
	Sound.muffle(true)
	Sound.play("guardlaugh" if known else "guardwhisper")
	_loosen()


func _swap(words: Array) -> void:
	var view: Variant = app._view
	if not view is View:
		return
	for pair: Array in [[TITLE, words[0]], ["The crypt falls silent", words[1]], ["Continue", words[2]]]:
		var found: Array = view.by_text(pair[0])
		if not found.is_empty():
			view.set_text(found[0], pair[1])


## Takes the words of the screen apart, so that each letter can fall by itself.
func _loosen() -> void:
	var view: Variant = app._view
	if not view is View:
		return
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.has("t")):
		var title: bool = View.text_of(node) == TITLE
		var pieces := []
		for text: Dictionary in node["t"]:
			var font: Font = view._font(text["f"], int(text.get("ls", 0)))
			var px := int(text["px"])
			var value: String = text["s"]
			var box: Rect2 = text["rect"]
			var wide := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var x: float = [box.position.x, box.get_center().x - wide / 2, box.end.x - wide][text["align"]]
			for i in value.length():
				var one := text.duplicate()
				one["s"] = value[i]
				one["align"] = 0
				one["rect"] = Rect2(x, box.position.y, box.size.x, box.size.y)
				x += font.get_string_size(value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				pieces.append(one)
				# Of the title only the first word holds: RUN.
				var falls := i > 3 if title else randf() < 0.45
				_letters.append([one, one["rect"].position, (0.25 + randf() * 1.3) if falls else INF, randf_range(-14, 14)])
		node["t"] = pieces


func _once(what: String, moment: float) -> bool:
	if wrong < moment or _done.has(what):
		return false
	_done[what] = true
	return true


func _jolt(seconds: float, pixels: float) -> void:
	_shake = maxf(_shake, seconds)
	_power = pixels
	if Meta.setting("haptics"):
		Input.vibrate_handheld(int(seconds * 120))


func _process(delta: float) -> void:
	if _ended:
		return
	age += delta
	_shake -= delta
	_stage.queue_redraw()
	if wrong < 0:
		if age >= (PEACE_KNOWN if known else PEACE):
			_go_wrong()
		return
	wrong += delta * _pace
	_slip()
	if not known:
		if _once("turn", 0.55):
			Sound.play("guardlaughlast")
			_turn_words()
		if _once("eye", PEEK):
			Sound.play("eyeopen")
	for i in 3:
		if _once("crack%d" % i, CRACK + i * 0.42):
			Sound.play("riftbreak")
			_jolt(0.12, 1.5 + i)
	if _once("glass", GLASS):
		_break_glass()
	for i in 3:
		if _once("claw%d" % i, CLAWS[i]):
			Sound.play("bonehand" if i != 1 else "realitytear")
			_jolt(0.2, 5.0)
			_knock(HANDS[i][0])
	if _once("tear", TEAR):
		Sound.hush("guardlaughlast", 0.0)
		Sound.play("riftopen")
		_jolt(0.7, 3.0)
	if _once("arms", ARMS):
		Sound.play("bonebreak")
	if _once("climb", CLIMB):
		Sound.play("guardrise")
		_jolt(1.6, 2.5)
	if _once("scream", FULL):
		Sound.play("guardscream")
		_jolt(0.5, 6.0)
	if _once("smash", SMASH):
		Sound.play("guardslam")
		Sound.play("explosion")
		_jolt(0.7, 11.0)
	if wrong >= END:
		_ended = true
		over.emit()


## Letters that have let go drop; the rest only tremble.
func _slip() -> void:
	for row: Array in _letters:
		var since: float = wrong - row[2]
		var off := Vector2(0, roundf(randf_range(-0.7, 0.7)) if wrong > row[2] * 0.4 or row[2] == INF else 0.0)
		if since > 0:
			off = Vector2(row[3] * since, 420.0 * since * since)
		row[0]["rect"] = Rect2(row[1] + off, row[0]["rect"].size)
	if app._view:
		app._view.queue_redraw()


func _turn_words() -> void:
	var view: Variant = app._view
	if not view is View:
		return
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.has("t")):
		var said := "".join(node["t"].map(func(t: Dictionary) -> String: return t["s"]))
		if not TURNED.has(said) or node["t"].is_empty():
			continue
		var model: Dictionary = node["t"][0]
		for one: Dictionary in node["t"]:
			_letters = _letters.filter(func(row: Array) -> bool: return not is_same(row[0], one))
		var font: Font = view._font(model["f"], int(model.get("ls", 0)))
		var wide := font.get_string_size(TURNED[said], HORIZONTAL_ALIGNMENT_LEFT, -1, int(model["px"])).x
		var text := model.duplicate()
		text["s"] = TURNED[said]
		var from: float = node["rect"].get_center().x - wide / 2
		if said == "5 / 5":
			from = model["rect"].position.x
			text["c"] = "rgb(255, 93, 108)"
		text["rect"] = Rect2(from, model["rect"].position.y, wide, model["rect"].size.y)
		node["t"] = [text]


# --- the glass ---

## From here on the screen is a picture of itself, in pieces.
func _break_glass() -> void:
	if not _shards.is_empty():
		return
	_done["glass"] = true
	if DisplayServer.get_name() != "headless":
		var picture := get_viewport().get_texture().get_image()
		if picture and not picture.is_empty():
			_glass = ImageTexture.create_from_image(picture)
	if app._view:
		app._view.hide()
	var points := []
	for y in SHARDS.y + 1:
		for x in SHARDS.x + 1:
			var at := Vector2(x, y) / Vector2(SHARDS)
			if x > 0 and x < SHARDS.x:
				at.x += randf_range(-0.36, 0.36) / SHARDS.x
			if y > 0 and y < SHARDS.y:
				at.y += randf_range(-0.36, 0.36) / SHARDS.y
			points.append(at)
	for y in SHARDS.y:
		for x in SHARDS.x:
			var a: Vector2 = points[y * (SHARDS.x + 1) + x]
			var b: Vector2 = points[y * (SHARDS.x + 1) + x + 1]
			var c: Vector2 = points[(y + 1) * (SHARDS.x + 1) + x + 1]
			var d: Vector2 = points[(y + 1) * (SHARDS.x + 1) + x]
			for corners: Array in ([[a, b, c], [a, c, d]] if (x + y) % 2 == 0 else [[a, b, d], [b, c, d]]):
				var middle: Vector2 = (corners[0] + corners[1] + corners[2]) / 3.0
				var way := (middle - Vector2(0.5, 0.45)) * Vector2(1.6, 1.0)
				# The tear begins in the middle and eats its way out; he breaks what is left.
				var free := TEAR + 0.1 + absf(middle.x - 0.5) * 3.2 + randf() * 0.25
				_shards.append([PackedVector2Array(corners), middle, way, randf_range(-5, 5), minf(free, SMASH + 0.02) if absf(middle.x - 0.5) < randf_range(0.17, 0.34) else SMASH + randf() * 0.06])


## A hand comes through: what was there flies out.
func _knock(at: Vector2) -> void:
	for shard: Array in _shards:
		var off: Vector2 = (shard[1] - at) * Vector2(1.8, 1.0)
		if off.length() < 0.13 and shard[4] > wrong:
			shard[4] = wrong + off.length() * 0.6
			shard[2] = off * 3.0 + Vector2(randf_range(-0.2, 0.2), 0.1)


func _draw_glass(size: Vector2) -> void:
	# Before he comes through, the two halves are pulled apart.
	var pull := clampf((wrong - TEAR) / 0.6, 0.0, 1.0) * 0.018
	var burst := wrong >= SMASH
	for shard: Array in _shards:
		var since: float = wrong - shard[4]
		var corners: PackedVector2Array = shard[0]
		var middle: Vector2 = shard[1]
		var at := middle + Vector2(pull * signf(middle.x - 0.5), 0)
		var turn := 0.0
		var grow := 1.0
		var tint := Color.WHITE
		if since > 0:
			var fly := since * (3.4 if burst else 1.0)
			at += shard[2] * fly * (1.5 if burst else 0.9) + Vector2(0, 1.4 * since * since * (0.4 if burst else 1.0))
			turn = shard[3] * since
			# What flies at the eye grows.
			grow = 1.0 + since * (1.2 if burst else 0.2)
			tint = Color.WHITE.lerp(Color(0.8, 0.55, 0.85), minf(since * 2.0, 1.0))
		if at.y > 1.4 or at.x < -0.4 or at.x > 1.4:
			continue
		var shape := PackedVector2Array()
		for corner: Vector2 in corners:
			shape.append(at * size + ((corner - middle) * size * grow).rotated(turn))
		if _glass:
			_stage.draw_colored_polygon(shape, tint, corners, _glass)
		else:
			_stage.draw_colored_polygon(shape, Color("231b40") * tint)
		if since > 0 or pull > 0 and absf(middle.x - 0.5) < 0.3:
			shape.append(shape[0])
			_stage.draw_polyline(shape, Color(1.0, 0.8, 0.95, 0.75 if since > 0 else 0.3), 1.0)


# --- what is behind it ---

func _strip(sprite: String, since: float, loop := false) -> int:
	var data := SpriteLibrary.entry(sprite)
	var frame := int(since * float(data["fps"]))
	return frame % int(data["frames"]) if loop else clampi(frame, 0, int(data["frames"]) - 1)


func _put(sprite: String, frame: int, at: Vector2, large: float, mirror := false, turn := 0.0, tint := Color.WHITE) -> void:
	var picture := SpriteLibrary.frame(sprite, frame)
	_stage.draw_set_transform(at, turn, Vector2(-large if mirror else large, large))
	_stage.draw_texture(picture, -picture.get_size() / 2.0, tint)
	_stage.draw_set_transform(Vector2.ZERO)


func _draw_behind(size: Vector2, large: float) -> void:
	_stage.draw_rect(Rect2(Vector2.ZERO, size).grow(20), INK)
	var wide := maxf(size.x / 480.0, large)
	_put("bg-ui-void", 0, size / 2.0, wide * 1.1)
	if wrong < TEAR:
		return
	var since := wrong - TEAR
	var middle := size * Vector2(0.5, 0.47)
	# The rift opens as high as the screen, and goes on opening while he comes.
	var gape := 1.75 * large * (1.0 + 0.35 * clampf((wrong - CLIMB) / 1.5, 0.0, 1.0))
	_put("room-dim-portal-in", _strip("room-dim-portal-in", since * 1.1), middle, gape)
	# Two arms first.
	if wrong > ARMS:
		var frame := clampi(2 + int((wrong - ARMS) * 13.0), 2, 6)
		var reach := large * (1.5 + 0.35 * clampf((wrong - CLIMB) / 1.0, 0.0, 1.0))
		for side: float in [-1.0, 1.0]:
			_put("fx-hands-wall", frame, middle + Vector2(side * 66.0 * reach, 18 * large), reach, side < 0, side * 0.12)
	if wrong < CLIMB:
		return
	# Then the crown, then all of him, until the screen is too small for him.
	var come := clampf((wrong - CLIMB) / (FULL - CLIMB), 0.0, 1.0)
	# He climbs by jerks: a pull, a breath, a pull.
	come = (floorf(come * 4.0) + smoothstep(0.0, 0.55, fmod(come * 4.0, 1.0))) / 4.0 if come < 1.0 else 1.0
	var tall := large * lerpf(0.42, 1.75, come * come)
	if wrong > SMASH:
		tall *= 1.0 + (wrong - SMASH) * 0.9
	var lit := lerpf(0.3, 1.12, come)
	var at := middle + Vector2(sin(wrong * 9.0) * 2.0 * large, lerpf(60.0, 34.0, come) * large)
	var striking := wrong > SMASH - 0.45
	var sprite := "bg-ui-guard-hit" if striking else "bg-ui-guard-idle"
	_put(sprite, _strip(sprite, wrong - SMASH + 0.45) if striking else _strip(sprite, wrong * 1.6, true), at, tall, false, 0.0, Color(lit, lit * 0.94, lit))


func _draw_stage() -> void:
	var size := _stage.size
	var large := size.y / 270.0
	var calm: bool = not Meta.setting("shake")
	var jitter := Vector2.ZERO
	if _shake > 0 and not calm:
		jitter = Vector2(randf_range(-_power, _power), randf_range(-_power, _power)) * large
	_stage.position = jitter
	if _shards.is_empty():
		if app._view and wrong >= 0:
			app._fit()
			app._view.position += jitter
		_draw_signs(size, large)
		return
	_draw_behind(size, large)
	if wrong < SMASH + 0.05:
		_draw_glass(size)
		_draw_hands(size, large)
	else:
		_draw_glass(size)
	if wrong > SMASH and wrong < SMASH + 0.12:
		_stage.draw_rect(Rect2(Vector2.ZERO, size).grow(20), Color(1, 0.92, 1, 0.3 if calm else 0.9))
	# It ends in the dark, and the hall comes out of it.
	_stage.draw_rect(Rect2(Vector2.ZERO, size).grow(20), Color(INK, clampf((wrong - END + 0.22) / 0.2, 0.0, 1.0)))


## Before the glass breaks: he looks out from behind the last panel, and the crack runs.
func _draw_signs(size: Vector2, large: float) -> void:
	if known and wrong < 0:
		_put("bg-ui-cracks", 1, size / 2.0, maxf(size.x / 480.0, large))
		return
	if wrong < 0:
		return
	if not known and wrong > PEEK and wrong < PEEK + PEEK_LONG and app._view:
		# In the measures of the design: the panel of the essence, whose upper edge he holds.
		var share := (wrong - PEEK) / PEEK_LONG
		var frame := clampi(int(share * 16.0), 0, 15)
		var times: float = app._view.scale.x
		var edge: Vector2 = app._view.position + Vector2(584, 230) * times
		var scale := times * 1.55
		for sprite: String in ["fx-final-fakewin-peek", "fx-final-fakewin-peek-hands"]:
			var picture := SpriteLibrary.frame(sprite, frame)
			var wide := picture.get_size()
			# Below the edge he is hidden; his fingers are not.
			var seen := Rect2(0, 0, wide.x, 78.0 if sprite.ends_with("peek") else wide.y)
			_stage.draw_texture_rect_region(picture, Rect2(edge - Vector2(wide.x / 2, 78.0) * scale, seen.size * scale), seen)
	if wrong > CRACK or known:
		_put("bg-ui-cracks", 2 if known else clampi(int((wrong - CRACK) / 0.42), 0, 2), size / 2.0, maxf(size.x / 480.0, large))
	if wrong > 0.4 and fmod(wrong, 0.7) < 0.16:
		_put("bg-rift-glitch", int(wrong * 12.0) % 12, size / 2.0, maxf(size.x / 480.0, large))
	for i in 3:
		if wrong > CLAWS[i] - 0.45:
			_hand("fx-ui-hand-tell", int((wrong - CLAWS[i] + 0.45) * 9.0), i, size, large)


func _hand(sprite: String, frame: int, i: int, size: Vector2, large: float, more := 0.0) -> void:
	var row: Array = HANDS[i]
	_put(sprite, clampi(frame, 0, int(SpriteLibrary.entry(sprite)["frames"]) - 1), size * row[0] + Vector2(0, more), row[1] * large, row[2], row[3])


func _draw_hands(size: Vector2, large: float) -> void:
	for i in 3:
		var since: float = wrong - CLAWS[i]
		if since < 0:
			_hand("fx-ui-hand-tell", int((since + 0.45) * 9.0), i, size, large)
		elif since < 0.25:
			_hand("fx-ui-hand-hit", int(since * 12.0), i, size, large)
		else:
			# They pull at the glass.
			_hand("fx-ui-hand-hold", int(wrong * 8.0) % 4, i, size, large, sin(wrong * 22.0) * 1.5 * large if wrong > TEAR else 0.0)
