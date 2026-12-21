class_name SpriteLibrary
## Builds SpriteFrames from the pack atlases (assets/atlas/*.json).

static var _cache: Dictionary = {}


static func entries(atlas: String) -> Array:
	if not _cache.has(atlas):
		var text := FileAccess.get_file_as_string("res://assets/atlas/%s.json" % atlas)
		var data: Variant = JSON.parse_string(text)
		_cache[atlas] = data["sprites"] if data is Dictionary else []
	return _cache[atlas]


static func texture_path(entry: Dictionary) -> String:
	return "res://" + String(entry["strip"]).replace("01_Sprites_1x/", "assets/sprites/")


## Animations of one group, e.g. ("02_Heroes", "knight") -> idle, run, ...
static func frames(atlas: String, group: String) -> SpriteFrames:
	var result := SpriteFrames.new()
	result.remove_animation(&"default")
	for entry: Dictionary in entries(atlas):
		if entry.get("group", "") != group:
			continue
		var animation := StringName(String(entry["id"]).get_slice("-", 2))
		result.add_animation(animation)
		result.set_animation_speed(animation, float(entry["fps"]))
		var strip: Texture2D = load(texture_path(entry))
		var size := Vector2(entry["width"], entry["height"])
		for i in int(entry["frames"]):
			var frame := AtlasTexture.new()
			frame.atlas = strip
			frame.region = Rect2(Vector2(i * size.x, 0), size)
			result.add_frame(animation, frame)
	return result
