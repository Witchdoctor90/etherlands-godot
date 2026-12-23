class_name SpriteLibrary
## Every sprite of the pack by id, built from the atlases (assets/atlas/*.json).

static var _atlases: Dictionary = {}
static var _index: Dictionary = {}
static var _frames: Dictionary = {}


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


## One frame of a sprite strip.
static func frame(id: String, index := 0) -> AtlasTexture:
	# Cached: a texture passed to draw_texture must outlive the draw call.
	var key := "%s:%d" % [id, index]
	if _frames.has(key):
		return _frames[key]
	var data := entry(id)
	var size := Vector2(data["width"], data["height"])
	var result := AtlasTexture.new()
	result.atlas = texture(id)
	result.region = Rect2(Vector2(index * size.x, 0), size)
	_frames[key] = result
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
