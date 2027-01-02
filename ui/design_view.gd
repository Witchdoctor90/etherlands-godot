extends Control
## Draws one baked design screen (ui/design/<id>.json) at 844x390 and handles its taps.
## Nodes are dictionaries: rect, styles, text runs and children. Binders change them
## (text, visibility, fill, action) and call queue_redraw().

const LEGIBLE := 13
## The side of the smallest thing a finger hits without aiming, in design units.
const FINGER := 48.0

signal chosen(action: String)
## A slider under the finger: its action and the value 0..1, many times in one drag.
signal slid(action: String, value: float)

const SIZE := Vector2(844, 390)
const DARK := Color("0b0816")

static var _fonts := {}
## Game time of the looping motion; shared, so a rebuilt screen does not start over.
static var _clock := 0.0
static var _images := {}
static var _gradients := {}
static var _colors := RegEx.create_from_string("rgba?\\(([^)]*)\\)([^,]*(?:\\([^)]*\\))?[^,]*)")

## Each item of a new screen takes this long to settle, the next starting a step later.
const SETTLE := 0.22
const STEP := 0.04
const LATEST := 0.4
const COUNT := 0.7
const FLASH := 0.45
const MOTES: Array[Color] = [Color("5cf0ff"), Color("ff8ad8"), Color("ffe45e")]

var tree: Dictionary
var id := ""
## Seconds since the screen came in; large while nothing is arriving.
var _since := 100.0
## Where the item being drawn has been pushed to on its way in.
var _off := Vector2.ZERO
var _flash := Rect2()
var _flashed := 100.0
## Numbers that run up to their value: [text, value, prefix].
var _counting: Array = []
var _last_tap := Rect2()
var _pressed: Dictionary = {}
var _dragged: Dictionary = {}


static func exists(id: String) -> bool:
	return FileAccess.file_exists("res://ui/design/%s.json" % id)


func setup(screen: String) -> void:
	id = screen
	tree = JSON.parse_string(FileAccess.get_file_as_string("res://ui/design/%s.json" % screen))
	_index(tree, {})
	size = SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP


## Every node learns its parent, its rectangle and how its texts are anchored.
func _index(node: Dictionary, up: Dictionary) -> void:
	node["up"] = up
	node["rect"] = Rect2(node["r"][0], node["r"][1], node["r"][2], node["r"][3])
	for text: Dictionary in node.get("t", []):
		var box := Rect2(text["r"][0], text["r"][1], text["r"][2], text["r"][3])
		text["rect"] = box
		text["align"] = 0
		var holder: Rect2 = node["rect"]
		# A text that hugs its element is placed by the element around it.
		if holder.size.x - box.size.x < 2 and not up.is_empty():
			holder = up["rect"]
		var left := box.position.x - holder.position.x
		var right := holder.end.x - box.end.x
		if left > 4 and absf(left - right) < 4:
			text["align"] = 1
		elif left > 24 and right < 4:
			text["align"] = 2
	for kid: Dictionary in node.get("kids", []):
		_index(kid, node)


# --- Queries used by the binders -------------------------------------------------

## All nodes, in drawing order, that pass the test.
func nodes(test: Callable, from: Dictionary = tree) -> Array:
	var found := []
	if test.call(from):
		found.append(from)
	for kid: Dictionary in from.get("kids", []):
		found.append_array(nodes(test, kid))
	return found


func by_class(cls: String, from: Dictionary = tree) -> Array:
	return nodes(func(n: Dictionary) -> bool: return cls in String(n.get("cls", "")).split(" "), from)


## Nodes whose own text is exactly this.
func by_text(value: String, from: Dictionary = tree) -> Array:
	return nodes(func(n: Dictionary) -> bool: return text_of(n) == value, from)


func first(value: String) -> Dictionary:
	var found := by_text(value)
	assert(not found.is_empty(), "No text in design: " + value)
	return found[0]


## The closest node around this one that has the class.
static func above(node: Dictionary, cls: String) -> Dictionary:
	while not node.is_empty() and not cls in String(node.get("cls", "")).split(" "):
		node = node["up"]
	return node


static func text_of(node: Dictionary) -> String:
	var parts := PackedStringArray()
	for text: Dictionary in node.get("t", []):
		parts.append(text["s"])
	return " ".join(parts)


## Replaces the words of a node; extra lines go below the first one.
func set_text(node: Dictionary, value: String) -> void:
	var texts: Array = node.get("t", [])
	if texts.is_empty():
		return
	var model: Dictionary = texts[0]
	var width: float = maxf(node["rect"].size.x, model["rect"].size.x)
	var lines := [value]
	if texts.size() > 1 or value.length() * model["px"] * 0.5 > width * 1.4:
		lines = _wrap(value, model, width)
	var step: float = texts[1]["rect"].position.y - model["rect"].position.y if texts.size() > 1 else model["rect"].size.y * 1.15
	var out := []
	for i in lines.size():
		var text := model.duplicate()
		text["s"] = lines[i]
		text["rect"] = Rect2(model["rect"].position + Vector2(0, step * i), model["rect"].size)
		out.append(text)
	node["t"] = out


## Splits words into lines no wider than the space.
func _wrap(value: String, model: Dictionary, width: float) -> Array:
	var font := _font(model["f"], int(model.get("ls", 0)))
	var lines := []
	var line := ""
	for word: String in value.split(" "):
		var longer := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, int(model["px"])).x > width + 2:
			lines.append(line)
			line = word
		else:
			line = longer
	lines.append(line)
	return lines


func replace(old: String, value: String) -> Dictionary:
	var node := first(old)
	set_text(node, value)
	return node


static func hide_node(node: Dictionary, hidden := true) -> void:
	node["hide"] = hidden


## Copies a subtree (for another row or card) and moves it.
func clone(node: Dictionary, offset: Vector2) -> Dictionary:
	var copy := _copy(node, node["up"], offset)
	node["up"]["kids"].append(copy)
	return copy


## Copies a subtree into another parent, moved by the offset.
func clone_into(node: Dictionary, parent: Dictionary, offset: Vector2) -> Dictionary:
	var copy := _copy(node, parent, offset)
	if not parent.has("kids"):
		parent["kids"] = []
	parent["kids"].append(copy)
	return copy


func _copy(node: Dictionary, up: Dictionary, offset: Vector2) -> Dictionary:
	var copy := node.duplicate()
	copy["up"] = up
	copy["rect"] = Rect2(node["rect"].position + offset, node["rect"].size)
	if node.has("t"):
		copy["t"] = node["t"].map(func(t: Dictionary) -> Dictionary:
			var text := t.duplicate()
			text["rect"] = Rect2(t["rect"].position + offset, t["rect"].size)
			return text)
	if node.has("kids"):
		copy["kids"] = node["kids"].map(func(k: Dictionary) -> Dictionary: return _copy(k, copy, offset))
	return copy


static func move(node: Dictionary, offset: Vector2) -> void:
	node["rect"] = Rect2(node["rect"].position + offset, node["rect"].size)
	for text: Dictionary in node.get("t", []):
		text["rect"] = Rect2(text["rect"].position + offset, text["rect"].size)
	for kid: Dictionary in node.get("kids", []):
		move(kid, offset)


static func remove(node: Dictionary) -> void:
	node["up"]["kids"].erase(node)


## Puts a picture of the pack into a node (icon, portrait), replacing what it showed.
static func set_sprite(node: Dictionary, id: String) -> void:
	node.erase("tile")
	node.erase("kids")
	node["sprite"] = id


## Changes a progress bar; value 0..1.
func set_bar(bar: Dictionary, value: float) -> void:
	for kid: Dictionary in bar.get("kids", []):
		if kid.has("fill"):
			kid["rect"] = Rect2(kid["rect"].position, Vector2(bar["rect"].size.x * clampf(value, 0, 1), kid["rect"].size.y))


## Makes a node tappable; the action goes to the app, or a Callable runs.
static func on(node: Dictionary, action: Variant) -> void:
	node["on"] = action


# --- Motion -----------------------------------------------------------------------

## Plays the arrival of a screen: cards and rows come one after another.
func enter() -> void:
	_since = 0.0
	if id == "Main":
		var order := by_class("logo") + nodes(func(n: Dictionary) -> bool:
			return n.has("on") and not "pill" in String(n.get("cls", "")))
		order.append_array(nodes(func(n: Dictionary) -> bool: return String(n.get("sprite", "")).begins_with("hero-")))
		for i in order.size():
			order[i]["delay"] = minf(i * STEP * 1.5, LATEST)
			# The buttons on the left come from the side, the rest rise.
			order[i]["from"] = Vector2(-40, 0) if order[i]["rect"].position.x < 300 else Vector2(0, 18)
	else:
		_stagger(tree, [0])
	if id.begins_with("Run"):
		for node: Dictionary in nodes(func(n: Dictionary) -> bool: return n.has("t")):
			for text: Dictionary in node["t"]:
				var s: String = text["s"]
				var digits := s.trim_prefix("+")
				if digits.is_valid_int() and int(digits) > 0:
					_counting.append([text, int(digits), "+" if s.begins_with("+") else ""])
					text["s"] = s.left(s.length() - digits.length()) + "0"


## Three or more siblings of one size are a list: they arrive in turn.
func _stagger(node: Dictionary, order: Array) -> void:
	var sizes := {}
	for kid: Dictionary in node.get("kids", []):
		var key := Vector2i(kid["rect"].size.round())
		sizes[key] = sizes.get(key, 0) + 1
	for kid: Dictionary in node.get("kids", []):
		var size_of: Vector2 = kid["rect"].size
		if sizes[Vector2i(size_of.round())] >= 3 and size_of.x >= 36 and size_of.y >= 30:
			kid["delay"] = minf(order[0] * STEP, LATEST)
			kid["from"] = Vector2(0, 16)
			order[0] += 1
		else:
			_stagger(kid, order)


## Brings one part of a screen that is already up into view.
func reveal(node: Dictionary) -> void:
	node["delay"] = 0.0
	node["from"] = Vector2(0, 6)
	_since = 0.0


## A bright burst where something was just bought.
func flash(where: Rect2) -> void:
	_flash = where
	_flashed = 0.0


func tapped() -> Rect2:
	return _last_tap


func _process(delta: float) -> void:
	var moving := _since < LATEST + maxf(SETTLE, COUNT) or _flashed < FLASH
	_since += delta
	_clock += delta
	_flashed += delta
	if not _counting.is_empty():
		var done := 1.0 - pow(1.0 - clampf((_since - 0.2) / COUNT, 0.0, 1.0), 2.0)
		for item: Array in _counting:
			item[0]["s"] = item[2] + str(roundi(item[1] * done))
		if done >= 1.0:
			_counting.clear()
		moving = true
	if moving or id == "Main" or _alive(tree):
		queue_redraw()


func _alive(node: Dictionary) -> bool:
	if node.get("hide", false):
		return false
	if _breathes(node.get("sprite", "")):
		return true
	return node.get("kids", []).any(_alive)


## Only standing figures loop; a chest or a burst must not start over.
static func _breathes(sprite: String) -> bool:
	return (sprite.ends_with("-idle") or "-idle-skin-" in sprite) and SpriteLibrary.has(sprite) and int(SpriteLibrary.entry(sprite)["frames"]) > 1


func _now() -> float:
	return _clock


## Embers drifting up behind the title.
func _motes() -> void:
	for i in 34:
		var seed_of := float(hash(i * 7919) % 1000) / 1000.0
		var speed := 9.0 + 22.0 * float(hash(i * 104729) % 1000) / 1000.0
		var up := fmod(_now() * speed + seed_of * 420.0, 420.0)
		var at := Vector2(fmod(i * 97.0 + sin(_now() * 0.7 + i) * 14.0, SIZE.x), SIZE.y + 15.0 - up)
		var glow := sin(PI * up / 420.0)
		var color := MOTES[i % MOTES.size()]
		draw_rect(Rect2((at / 3.0).floor() * 3.0 - Vector2(3, 3), Vector2(9, 9)), Color(color, 0.1 * glow))
		draw_rect(Rect2((at / 3.0).floor() * 3.0, Vector2(3, 3)), Color(color, 0.75 * glow))


## A stripe of light that crosses the main button now and then.
func _shine(rect: Rect2) -> void:
	var at := fmod(_now(), 3.2) / 0.55
	if at > 1.0:
		return
	var x := rect.position.x - 60.0 + (rect.size.x + 90.0) * at
	var stripe := PackedVector2Array([Vector2(x + 24, rect.position.y), Vector2(x + 48, rect.position.y),
		Vector2(x + 24, rect.end.y), Vector2(x, rect.end.y)])
	var box := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(stripe, box):
		if not Geometry2D.triangulate_polygon(piece).is_empty():
			draw_colored_polygon(piece, Color(1, 1, 1, 0.35))


func _burst() -> void:
	var done := _flashed / FLASH
	draw_rect(_flash, Color(1, 1, 1, 0.8 * maxf(1.0 - done * 2.0, 0.0)))
	draw_rect(_flash.grow(18.0 * done), Color(1.0, 0.9, 0.4, 1.0 - done), false, 3.0)
	for i in 14:
		var way := Vector2.from_angle(TAU * i / 14.0 + 0.3)
		var at := _flash.get_center() + way * (20.0 + (50.0 + 30.0 * (i % 3)) * done) + Vector2(0, 40.0 * done * done)
		draw_rect(Rect2((at / 3.0).floor() * 3.0, Vector2(6, 6)), Color(MOTES[i % MOTES.size()], 1.0 - done))


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	_off = Vector2.ZERO
	_node(tree, Color.WHITE)
	if _flashed < FLASH:
		_burst()


func _node(node: Dictionary, tint: Color) -> void:
	if node.get("hide", false):
		return
	tint.a *= node.get("op", 1.0)
	var back := _off
	var bob := Vector2.ZERO
	if node.has("delay"):
		var p := clampf((_since - node["delay"]) / SETTLE, 0.0, 1.0)
		tint.a *= p
		bob = (node["from"] * pow(1.0 - p, 2.0)).round()
	if "logo" in String(node.get("cls", "")).split(" "):
		bob.y += roundf(sin(_now() * 1.6) * 1.5) * 2.0
	var filter: String = node.get("filter", "")
	if filter.begins_with("brightness"):
		var light := filter.to_float() if filter.to_float() > 0 else float(filter.get_slice("(", 1))
		tint *= Color(light, light, light, 1)
	var rect: Rect2 = node["rect"]
	if is_same(node, _pressed):
		bob.y += 3
	_off += bob
	if _off != back:
		draw_set_transform(_off)
	var cls := String(node.get("cls", "")).split(" ")
	if node.get("type", "") == "range":
		_slider(node, tint)
	elif "tg" in cls:
		_toggle(node, tint)
	else:
		var shadows := _shadows(node.get("sh", ""))
		if filter.begins_with("drop-shadow"):
			_glow(rect, _color(filter), tint)
		for i in range(shadows.size() - 1, -1, -1):
			if not shadows[i]["inset"]:
				_outset(rect, shadows[i], tint)
		if node.has("bg"):
			draw_rect(rect, _color(node["bg"]) * tint)
		if node.has("tile"):
			_tile(rect, node["tile"], tint)
		if node.has("grad"):
			_gradient(rect, node["grad"], tint)
		if id == "Main" and is_same(node, tree):
			_motes()
		if node.has("img"):
			_image(rect, _design(node["img"]), node.get("flip", false), tint)
		if node.has("sprite") and SpriteLibrary.has(node["sprite"]):
			var picture: String = node["sprite"]
			var index := 0
			if _breathes(picture):
				var data := SpriteLibrary.entry(picture)
				# Neighbours do not breathe in step.
				index = int(_now() * float(data.get("fps", 6)) + rect.position.x / 90.0) % int(data["frames"])
			# Foes stand on canvases made for their widest blow: a slot shows the body alone.
			if Data.enemies.has(picture) or picture.begins_with("mini-"):
				var body := SpriteLibrary.icon(picture)
				var most := rect.size * 0.86
				# All fill the slot alike, whatever their size in the game.
				var size := body.get_size() * minf(most.x / body.get_width(), most.y / body.get_height())
				draw_texture_rect(body, Rect2(rect.get_center() - size / 2.0, size), false, tint)
			else:
				_fit(rect, SpriteLibrary.icon(picture) if Data.weapons.has(picture) else SpriteLibrary.frame(picture, index), tint)
				# A rare outfit is shown with its glow on.
				if "-skin-" in picture and SpriteLibrary.has(picture + "-light"):
					_fit(rect, SpriteLibrary.frame(picture + "-light", index), tint)
		for i in range(shadows.size() - 1, -1, -1):
			if shadows[i]["inset"]:
				_inset(rect, shadows[i], tint)
		if node.has("top"):
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, node["top"][0])), _color(node["top"][1]) * tint)
		if "bar" in cls:
			# The fill goes under the notches of the bar.
			for kid: Dictionary in node.get("kids", []):
				_node(kid, tint)
			for x in range(12, int(rect.size.x), 15):
				draw_rect(Rect2(rect.position + Vector2(x, 0), Vector2(minf(3, rect.size.x - x), rect.size.y)), Color(DARK, 0.45) * tint)
		else:
			for kid: Dictionary in node.get("kids", []):
				_node(kid, tint)
		var logo: bool = not node["up"].is_empty() and "logo" in String(node["up"].get("cls", "")).split(" ")
		for text: Dictionary in node.get("t", []):
			if logo:
				_wave(text, tint)
			else:
				_text(text, tint)
		if id == "Main" and "gd" in cls and "btn" in cls:
			_shine(rect)
	if _off != back:
		_off = back
		draw_set_transform(_off)


func _outset(rect: Rect2, shadow: Dictionary, tint: Color) -> void:
	var box := Rect2(rect.position + shadow["offset"], rect.size).grow(shadow["spread"])
	var color: Color = shadow["color"] * tint
	if shadow["blur"] > 0:
		_glow(box, shadow["color"], tint, shadow["blur"])
	# Outlines must not fill the middle of see-through boxes.
	elif box.position.x < rect.position.x:
		draw_rect(Rect2(box.position.x, box.position.y, rect.position.x - box.position.x, box.size.y), color)
	elif box.end.x > rect.end.x and shadow["spread"] == 0:
		draw_rect(Rect2(rect.end.x, box.position.y, box.end.x - rect.end.x, box.size.y), color)
	elif box.position.y < rect.position.y:
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x, rect.position.y - box.position.y), color)
	elif box.end.y > rect.end.y and shadow["spread"] == 0:
		draw_rect(Rect2(box.position.x, rect.end.y, box.size.x, box.end.y - rect.end.y), color)
	else:
		draw_rect(box, color)


func _inset(rect: Rect2, shadow: Dictionary, tint: Color) -> void:
	var color: Color = shadow["color"] * tint
	var offset: Vector2 = shadow["offset"]
	if offset.y > 0:
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, offset.y)), color)
	elif offset.y < 0:
		draw_rect(Rect2(rect.position.x, rect.end.y + offset.y, rect.size.x, -offset.y), color)
	if offset.x > 0:
		draw_rect(Rect2(rect.position, Vector2(offset.x, rect.size.y)), color)
	elif offset.x < 0:
		draw_rect(Rect2(rect.end.x + offset.x, rect.position.y, -offset.x, rect.size.y), color)
	if offset == Vector2.ZERO and shadow["spread"] > 0:
		var w: float = shadow["spread"]
		draw_rect(rect.grow(-w / 2), color, false, w)


func _glow(rect: Rect2, color: Color, tint: Color, blur := 12.0) -> void:
	for i in range(1, 7):
		var fade := color
		fade.a *= 0.16 * (1.0 - i / 7.0)
		draw_rect(rect.grow(blur * i / 6.0), fade * tint)


func _tile(rect: Rect2, tile: Array, tint: Color) -> void:
	var texture := _design(tile[0])
	var at := String(tile[1]).split(" ")
	var scaled := texture.get_size()
	if String(tile[2]) != "auto":
		var parts := String(tile[2]).split(" ")
		scaled = Vector2(parts[0].to_float(), parts[1].to_float())
	var from := -Vector2(at[0].to_float(), at[1].to_float())
	var ratio := texture.get_size() / scaled
	var area := rect.size.min(scaled - from)
	# An icon the design enlarges still shows one cell of its sheet.
	var cell: int = {"b49c04ea": 36, "fd8bcbfd": 24}.get(tile[0], 0)
	if cell > 0 and rect.size.x > cell:
		draw_texture_rect_region(texture, rect, Rect2(from * ratio, Vector2(cell, cell) * ratio), tint)
		return
	draw_texture_rect_region(texture, Rect2(rect.position, area), Rect2(from * ratio, area * ratio), tint)


func _image(rect: Rect2, texture: Texture2D, flip: bool, tint: Color) -> void:
	if flip:
		draw_set_transform(_off + Vector2(rect.end.x + rect.position.x, 0), 0, Vector2(-1, 1))
	draw_texture_rect(texture, rect, false, tint)
	if flip:
		draw_set_transform(_off)


## A pack sprite centred in the node at the largest whole scale.
func _fit(rect: Rect2, texture: Texture2D, tint: Color) -> void:
	var fit := minf(rect.size.x / texture.get_width(), rect.size.y / texture.get_height())
	var times := floorf(fit) if fit >= 1 else fit
	var area := texture.get_size() * times
	draw_texture_rect(texture, Rect2((rect.get_center() - area / 2).floor(), area), false, tint)


func _gradient(rect: Rect2, css: String, tint: Color) -> void:
	if not _gradients.has(css):
		var gradient := Gradient.new()
		var colors := PackedColorArray()
		var stops := []
		for match in _colors.search_all(css):
			colors.append(_color(match.get_string(0)))
			var after := match.get_string(2).strip_edges()
			stops.append(after.to_float() / 100.0 if after.ends_with("%") else -1.0)
		if "transparent" in css:
			colors.append(Color(colors[colors.size() - 1], 0))
			stops.append(css.get_slice("transparent ", 1).to_float() / 100.0)
		var offsets := PackedFloat32Array()
		for i in stops.size():
			offsets.append(stops[i] if stops[i] >= 0 else float(i) / maxi(1, stops.size() - 1))
		gradient.offsets = offsets
		gradient.colors = colors
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 128
		texture.height = 128
		if css.begins_with("radial"):
			texture.fill = GradientTexture2D.FILL_RADIAL
			texture.fill_from = Vector2(0.5, 0.5)
			texture.fill_to = Vector2(1.0, 0.5)
		else:
			texture.fill_to = Vector2(0, 1)
		_gradients[css] = texture
	var picture: Texture2D = _gradients[css]
	if not css.begins_with("radial"):
		draw_texture_rect(picture, rect, false, tint)
		return
	var center := Vector2(0.5, 0.5)
	if " at " in css and "%" in css.get_slice(",", 0):
		var at := css.get_slice(" at ", 1).get_slice(",", 0).split(" ")
		center = Vector2(at[0].to_float(), at[1].to_float()) / 100.0
	var far := Vector2(maxf(center.x, 1 - center.x), maxf(center.y, 1 - center.y)) * rect.size
	var radius := Vector2.ONE * far.length()
	if css.begins_with("radial-gradient(ellipse"):
		radius = far * sqrt(2.0)
	var whole := Rect2(rect.position + center * rect.size - radius, radius * 2)
	var part := whole.intersection(rect)
	var ratio := picture.get_size() / whole.size
	draw_texture_rect_region(picture, part, Rect2((part.position - whole.position) * ratio, part.size * ratio), tint)
	# Outside the circle the last colour goes on.
	var edge: Color = picture.gradient.colors[picture.gradient.colors.size() - 1]
	if edge.a > 0 and not whole.encloses(rect):
		if whole.position.x > rect.position.x:
			draw_rect(Rect2(rect.position, Vector2(whole.position.x - rect.position.x, rect.size.y)), edge * tint)
		if whole.end.x < rect.end.x:
			draw_rect(Rect2(whole.end.x, rect.position.y, rect.end.x - whole.end.x, rect.size.y), edge * tint)


func _text(text: Dictionary, tint: Color) -> void:
	var font := _font(text["f"], int(text.get("ls", 0)))
	var px := int(text["px"])
	var box: Rect2 = text["rect"]
	var value: String = text["s"]
	# Small print is hard to read on a phone: it grows wherever its box has the room.
	if px < LEGIBLE and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, LEGIBLE).x <= box.size.x + 2:
		px = LEGIBLE
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := box.position.x
	if text["align"] == 1:
		x = box.get_center().x - width / 2
	elif text["align"] == 2:
		x = box.end.x - width
	var base := box.position.y + (box.size.y - font.get_ascent(px) - font.get_descent(px)) / 2 + font.get_ascent(px)
	var at := Vector2(x, base).round()
	var shadows := _shadows(text.get("sh", ""))
	for i in range(shadows.size() - 1, -1, -1):
		var shadow: Dictionary = shadows[i]
		if shadow["blur"] > 0:
			var glow: Color = shadow["color"]
			glow.a *= 0.18
			draw_string_outline(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(shadow["blur"] * 0.6), glow * tint)
		else:
			draw_string(font, at + shadow["offset"], value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shadow["color"] * tint)
	var color := _color(text["c"]) * tint
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	if text.get("strike", false):
		draw_rect(Rect2(x, box.get_center().y, width, 2), color)


## The title: a crest of light runs through the letters, lifting each in turn.
func _wave(text: Dictionary, tint: Color) -> void:
	var font := _font(text["f"], int(text.get("ls", 0)))
	var px := int(text["px"])
	var value: String = text["s"]
	var box: Rect2 = text["rect"]
	var x := box.position.x
	for i in value.length():
		var letter := value[i]
		var crest := maxf(1.0 - absf(fmod(_now(), 4.0) * 700.0 - x) / 45.0, 0.0)
		var one := text.duplicate()
		one["s"] = letter
		one["align"] = 0
		one["rect"] = Rect2(x, box.position.y - roundf(crest * 2.0) * 3.0, box.size.x, box.size.y)
		if crest > 0.5:
			one["c"] = "rgb(255, 255, 255)"
		_text(one, tint)
		x += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _slider(node: Dictionary, tint: Color) -> void:
	var rect: Rect2 = node["rect"]
	var value: float = node["value"]
	var fill := Color("ff4fc0") if "mg" in String(node.get("cls", "")) else Color("27d3f5")
	draw_rect(rect.grow_individual(3, 0, 3, 0), DARK * tint)
	draw_rect(rect.grow_individual(0, 3, 0, 3), DARK * tint)
	draw_rect(rect, Color("171229") * tint)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * value, rect.size.y)), fill * tint)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3)), Color(DARK, 0.55) * tint)
	var knob := Rect2(rect.position.x + (rect.size.x - 15) * value, rect.get_center().y - 19.5, 15, 39)
	draw_rect(knob.grow_individual(3, 0, 3, 0), DARK * tint)
	draw_rect(knob.grow_individual(0, 3, 0, 3), DARK * tint)
	draw_rect(knob, Color("d8d0f5") * tint)
	draw_rect(Rect2(knob.position, Vector2(15, 3)), Color.WHITE * tint)
	draw_rect(Rect2(knob.position + Vector2(0, 33), Vector2(15, 6)), Color("9a8cd6") * tint)


func _toggle(node: Dictionary, tint: Color) -> void:
	var rect: Rect2 = node["rect"]
	var checked := false
	for kid: Dictionary in node.get("kids", []):
		if kid.get("type", "") == "checkbox":
			checked = kid["value"]
	draw_rect(rect.grow_individual(3, 0, 3, 0), DARK * tint)
	draw_rect(rect.grow_individual(0, 3, 0, 3), DARK * tint)
	draw_rect(rect, Color("25a04a" if checked else "171229") * tint)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3)), DARK * tint)
	var knob := Rect2(rect.position + Vector2(42 if checked else 6, 6), Vector2(24, 24))
	draw_rect(knob, Color("5cf07f" if checked else "6d5fae") * tint)
	draw_rect(Rect2(knob.position, Vector2(24, 3)), Color("c9ffd8" if checked else "9a8cd6") * tint)
	draw_rect(Rect2(knob.position + Vector2(0, 21), Vector2(24, 3)), Color("25a04a" if checked else "4b3f82") * tint)


# --- Parsing and resources --------------------------------------------------------

static func _color(css: String) -> Color:
	var values := css.get_slice("(", 1).get_slice(")", 0).split(",")
	if values.size() < 3:
		return Color.TRANSPARENT
	return Color(values[0].to_float() / 255.0, values[1].to_float() / 255.0, values[2].to_float() / 255.0,
		values[3].to_float() if values.size() > 3 else 1.0)


## "rgb(..) 3px 0px 0px 0px inset, ..." as colour, offset, blur, spread.
static func _shadows(css: String) -> Array:
	var out := []
	for match in _colors.search_all(css):
		var rest := match.get_string(2)
		var parts := rest.strip_edges().split(" ", false)
		out.append({"color": _color(match.get_string(0)), "inset": "inset" in rest,
			"offset": Vector2(parts[0].to_float(), parts[1].to_float()),
			"blur": parts[2].to_float() if parts.size() > 2 else 0.0,
			"spread": parts[3].to_float() if parts.size() > 3 else 0.0})
	return out


static func _design(id: String) -> Texture2D:
	if not _images.has(id):
		_images[id] = load("res://assets/design/%s.png" % id)
	return _images[id]


static func _font(kind: String, spacing: int) -> Font:
	var key := "%s%d" % [kind, spacing]
	if not _fonts.has(key):
		var path: String = {"h": "press-start-2p-latin-400", "b": "pixelify-sans-latin-700", "r": "pixelify-sans-latin-400"}[kind]
		var font := FontVariation.new()
		font.base_font = load("res://assets/fonts/%s-normal.woff2" % path)
		font.spacing_glyph = spacing
		# The pixel fonts' "fi" ligature loses the dot and reads as a typo.
		font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("liga"): 0}
		_fonts[key] = font
	return _fonts[key]


# --- Input ------------------------------------------------------------------------

func _drag(x: float) -> void:
	var rect: Rect2 = _dragged["rect"]
	var value := clampf(snappedf((x - rect.position.x) / rect.size.x, 0.05), 0.0, 1.0)
	if value != _dragged["value"]:
		_dragged["value"] = value
		if _dragged.has("readout"):
			set_text(_dragged["readout"], str(roundi(value * 100)))
		slid.emit(_dragged["on"], value)
		queue_redraw()


func _hit(node: Dictionary, at: Vector2) -> Dictionary:
	if node.get("hide", false):
		return {}
	var kids: Array = node.get("kids", [])
	for i in range(kids.size() - 1, -1, -1):
		var found := _hit(kids[i], at)
		if not found.is_empty():
			return found
	var reach: Rect2 = node["rect"].grow(3)
	if node.get("type", "") == "range":
		reach = node["rect"].grow_individual(8, 16, 8, 16)
	return node if node.has("on") and reach.has_point(at) else {}


## The action under a finger: what is drawn there, or else the nearest button that is
## smaller than a finger and close by. A button that cannot be pressed now keeps its ground.
func target(at: Vector2) -> Dictionary:
	var found := _hit(tree, at)
	if not found.is_empty() and not is_same(found, tree):
		return found
	var near := {"node": found, "gap": INF}
	if not _dimmed(tree, at):
		_near(tree, at, near)
	return near["node"]


func _near(node: Dictionary, at: Vector2, best: Dictionary) -> void:
	if node.get("hide", false):
		return
	if node.has("on") and not is_same(node, tree):
		var area: Rect2 = node["rect"]
		var reach := area.grow_individual(maxf(FINGER - area.size.x, 0) / 2, maxf(FINGER - area.size.y, 0) / 2,
			maxf(FINGER - area.size.x, 0) / 2, maxf(FINGER - area.size.y, 0) / 2)
		var gap := at.distance_to(at.clamp(area.position, area.end))
		if reach.has_point(at) and gap < best["gap"]:
			best["node"] = node
			best["gap"] = gap
	for kid: Dictionary in node.get("kids", []):
		_near(kid, at, best)


func _dimmed(node: Dictionary, at: Vector2) -> bool:
	if node.get("hide", false):
		return false
	if float(node.get("op", 1.0)) < 1.0 and node.has("t") and Rect2(node["rect"]).has_point(at):
		return true
	return node.get("kids", []).any(func(kid: Dictionary) -> bool: return _dimmed(kid, at))


## An animation of the pack on top of the screen, in design coordinates.
func play(sprite: String, at: Vector2, times := 2.0, forever := false) -> void:
	var node := AnimatedSprite2D.new()
	node.sprite_frames = SpriteLibrary.animations({"idle": sprite}, ["idle"])
	node.sprite_frames.set_animation_loop(&"idle", forever)
	node.position = at
	node.scale = Vector2.ONE * times
	add_child(node)
	if not forever:
		node.animation_finished.connect(node.queue_free)
	node.play(&"idle")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not _dragged.is_empty():
			_drag(event.position.x)
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not _dragged.is_empty() and not event.pressed:
		_dragged = {}
		return
	var node := target(event.position)
	if event.pressed and node.get("type", "") == "range":
		# A slider answers at once and follows the finger until it lifts.
		_dragged = node
		_drag(event.position.x)
		return
	if event.pressed:
		_pressed = node
	else:
		var same := is_same(node, _pressed)
		_pressed = {}
		if same and not node.is_empty():
			_last_tap = node["rect"]
			var action: Variant = node["on"]
			if action is Callable:
				action.call()
			else:
				chosen.emit(action)
	queue_redraw()
