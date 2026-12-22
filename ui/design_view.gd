extends Control
## Draws one baked design screen (ui/design/<id>.json) at 844x390 and handles its taps.
## Nodes are dictionaries: rect, styles, text runs and children. Binders change them
## (text, visibility, fill, action) and call queue_redraw().

signal chosen(action: String)
## A slider under the finger: its action and the value 0..1, many times in one drag.
signal slid(action: String, value: float)

const SIZE := Vector2(844, 390)
const DARK := Color("0b0816")

static var _fonts := {}
static var _images := {}
static var _gradients := {}
static var _colors := RegEx.create_from_string("rgba?\\(([^)]*)\\)([^,]*(?:\\([^)]*\\))?[^,]*)")

var tree: Dictionary
var _pressed: Dictionary = {}
var _dragged: Dictionary = {}


static func exists(id: String) -> bool:
	return FileAccess.file_exists("res://ui/design/%s.json" % id)


func setup(id: String) -> void:
	tree = JSON.parse_string(FileAccess.get_file_as_string("res://ui/design/%s.json" % id))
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


# --- Drawing ----------------------------------------------------------------------

func _draw() -> void:
	_node(tree, Color.WHITE)


func _node(node: Dictionary, tint: Color) -> void:
	if node.get("hide", false):
		return
	tint.a *= node.get("op", 1.0)
	var filter: String = node.get("filter", "")
	if filter.begins_with("brightness"):
		var light := filter.to_float() if filter.to_float() > 0 else float(filter.get_slice("(", 1))
		tint *= Color(light, light, light, 1)
	var rect: Rect2 = node["rect"]
	var shift := Vector2(0, 3) if is_same(node, _pressed) else Vector2.ZERO
	if shift != Vector2.ZERO:
		draw_set_transform(shift)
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
		if node.has("img"):
			_image(rect, _design(node["img"]), node.get("flip", false), tint)
		if node.has("sprite") and SpriteLibrary.has(node["sprite"]):
			_fit(rect, SpriteLibrary.frame(node["sprite"]), tint)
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
		for text: Dictionary in node.get("t", []):
			_text(text, tint)
	if shift != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO)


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
		draw_set_transform(Vector2(rect.end.x + rect.position.x, 0), 0, Vector2(-1, 1))
	draw_texture_rect(texture, rect, false, tint)
	if flip:
		draw_set_transform(Vector2.ZERO)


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
	var node := _hit(tree, event.position)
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
			var action: Variant = node["on"]
			if action is Callable:
				action.call()
			else:
				chosen.emit(action)
	queue_redraw()
