class_name SpriteLibrary
## Every sprite of the pack by id, built from the atlases (assets/atlas/*.json).

static var _atlases: Dictionary = {}
static var _index: Dictionary = {}
static var _frames: Dictionary = {}
static var _warming: Dictionary = {}
## The empty room the importer leaves round a packed frame, in its pixels.
const MARGIN := 12.0


static func entries(atlas: String) -> Array:
	if not _atlases.has(atlas):
		var text := FileAccess.get_file_as_string("res://assets/atlas/%s.json" % atlas)
		var data: Variant = JSON.parse_string(text)
		_atlases[atlas] = data["sprites"] if data is Dictionary else []
	return _atlases[atlas]


static func ids() -> Array:
	_build_index()
	return _index.keys()


## The icon of an ailment: the pack has none called "conduct", which only makes a foe weaker.
static func status_icon(status: String) -> String:
	return "icon-st-" + {"conduct": "marked"}.get(status, status)


static func has(id: String) -> bool:
	_build_index()
	return _index.has(id)


static func entry(id: String) -> Dictionary:
	_build_index()
	assert(_index.has(id), "Unknown sprite: " + id)
	return _index.get(id, {})


static func texture_path(data: Dictionary) -> String:
	return "res://" + String(data["strip"]).replace("01_Sprites_1x/", "assets/sprites/")


static func texture(id: String) -> Texture2D:
	return load(texture_path(entry(id)))


## One frame of a sprite. Dense and packed art comes as a HiTexture, the rest as an AtlasTexture;
## both report the size the sprite has in the world.
static func frame(id: String, index := 0) -> Texture2D:
	# Cached: a texture passed to draw_texture must outlive the draw call.
	var key := "%s:%d" % [id, index]
	if _frames.has(key):
		return _frames[key]
	var data := entry(id)
	var result: Texture2D
	if data.has("trim"):
		result = _packed(data, index, false)
	else:
		var plain := AtlasTexture.new()
		plain.atlas = texture(id)
		var size := Vector2(data["width"], data["height"])
		plain.region = Rect2(Vector2(index * size.x, 0), size)
		result = plain
	_frames[key] = result
	return result


## The first frame without its empty borders: what a slot or a button shows.
static func icon(id: String) -> Texture2D:
	var data := entry(id)
	if not data.has("trim"):
		return frame(id)
	var key := "%s:icon" % id
	if not _frames.has(key):
		_frames[key] = _packed(data, 0, true)
	return _frames[key]


## What of the canvas the sprite really covers, in world pixels from its centre.
static func body(id: String) -> Rect2:
	var data := entry(id)
	var canvas := Vector2(data["width"], data["height"])
	if not data.has("trim"):
		return Rect2(-canvas / 2.0, canvas)
	var trim: Array = data["trim"]
	var density := float(data["density"])
	var room := 0.0 if data["width"] >= 480 else MARGIN
	return Rect2((Vector2(trim[0], trim[1]) + Vector2(room, room)) / density - canvas / 2.0,
		(Vector2(trim[2], trim[3]) - Vector2(room, room) * 2.0) / density)


## The pixels of one frame as drawn, however dense.
static func image(id: String, index := 0) -> Image:
	var found := frame(id, index)
	return (found as HiTexture).picture() if found is HiTexture else found.get_image()


## A free texture of one frame, for what cannot take a frame of a sheet (a tiled line).
static func loose(id: String) -> ImageTexture:
	var result := ImageTexture.create_from_image(image(id))
	var data := entry(id)
	result.set_size_override(Vector2i(int(data["width"]), int(data["height"])))
	return result


## Starts reading sheets in the background, so that the first frame does not stall the game.
static func warm(ids: Array) -> void:
	for id: String in ids:
		if not has(id):
			continue
		var path := texture_path(entry(id))
		if not _warming.has(path) and not ResourceLoader.has_cached(path):
			ResourceLoader.load_threaded_request(path)
			_warming[path] = true


## Lets go of every sheet nothing on screen holds.
static func forget() -> void:
	for path: String in _warming:
		ResourceLoader.load_threaded_get(path)
	_warming.clear()
	_frames.clear()


static func _packed(data: Dictionary, index: int, bare: bool) -> HiTexture:
	var density := float(data["density"])
	var trim: Array = data["trim"]
	var cell := Vector2(trim[2], trim[3])
	var cols := int(data["cols"])
	var result := HiTexture.new()
	result.sheet = load(texture_path(data))
	result.density = density
	result.source = Rect2(Vector2(index % cols, index / cols) * cell, cell)
	result.canvas = Vector2i(int(data["width"]), int(data["height"]))
	result.placed = Rect2(Vector2(trim[0], trim[1]) / density, cell / density)
	if bare:
		# Screens are packed without margins: there is nothing to take off.
		var room := minf(MARGIN, (minf(cell.x, cell.y) - 1) / 2.0)
		if data["width"] >= 480:
			room = 0.0
		result.source = result.source.grow(-room)
		result.canvas = Vector2i((result.source.size / density).ceil())
		result.placed = Rect2(Vector2.ZERO, result.source.size / density)
	return result


## Named animations from several sprites, e.g. {"idle": "slime"}.
static func animations(map: Dictionary, one_shot: Array = []) -> SpriteFrames:
	var result := SpriteFrames.new()
	result.remove_animation(&"default")
	for animation: String in map:
		_add(result, StringName(animation), map[animation])
		result.set_animation_loop(animation, not animation in one_shot)
	return result


## Animations of one group, e.g. ("02_Heroes", "knight") -> idle, run, ...
static func frames(atlas: String, group: String) -> SpriteFrames:
	var map := {}
	for data: Dictionary in entries(atlas):
		if data.get("group", "") == group:
			map[String(data["id"]).get_slice("-", 2)] = data["id"]
	return animations(map)


static func _add(target: SpriteFrames, animation: StringName, id: String) -> void:
	var data := entry(id)
	target.add_animation(animation)
	target.set_animation_speed(animation, maxf(float(data["fps"]), 1.0))
	for i in int(data["frames"]):
		target.add_frame(animation, frame(id, i))


static func _build_index() -> void:
	if not _index.is_empty():
		return
	var directory := DirAccess.open("res://assets/atlas")
	for file in directory.get_files():
		if not file.ends_with(".json") or not file[0].is_valid_int():
			continue
		for data: Dictionary in entries(file.get_basename()):
			_index[data["id"]] = data
