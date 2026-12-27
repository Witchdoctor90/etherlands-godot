extends RefCounted
## Puts the contour of rim.gdshader on an animated sprite.

const SHADER := preload("res://game/rim.gdshader")
## Foes glow in their own colour; this one stands for a body with no colour to speak of.
const PALE := Color(0.82, 0.84, 0.94)
## Colours already read off the sprites, by sheet and place on it: a key that holds no texture.
static var _own := {}
## The hero's aura when the weapon in hand has no element.
const HERO := Color(0.5, 0.85, 1.0)


## A colour left fully transparent means: take it from the sprite itself.
static func dress(sprite: AnimatedSprite2D, color := Color.TRANSPARENT, living := false) -> void:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("rim", color)
	material.set_shader_parameter("living", living)
	sprite.material = material
	# Strips differ in frame width: the shader follows the one on show.
	var fit := func() -> void:
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(sprite.animation):
			var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
			if frame:
				var dense := frame as HiTexture
				material.set_shader_parameter("cell", dense.source.size if dense else frame.get_size())
				material.set_shader_parameter("thick", dense.density if dense else 1.0)
				if color.a == 0.0:
					# One reading for all the animations of a body: it takes the whole sheet back from the card.
					var calm := sprite.sprite_frames.has_animation(&"idle")
					material.set_shader_parameter("rim", colour_of(sprite.sprite_frames.get_frame_texture(&"idle", 0) if calm else frame))
	sprite.animation_changed.connect(fit)
	sprite.sprite_frames_changed.connect(fit)
	fit.call()


## The leading hue of a frame, made bright enough to read on a dark floor.
static func colour_of(frame: Texture2D) -> Color:
	var key := _key(frame)
	if _own.has(key):
		return _own[key]
	var image := (frame as HiTexture).picture() if frame is HiTexture else frame.get_image()
	var weights := PackedFloat32Array()
	weights.resize(12)
	var sums: Array[Vector3] = []
	sums.resize(12)
	sums.fill(Vector3.ZERO)
	var body := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a < 0.9 or pixel.v < 0.25:
				continue
			body += 1.0
			var weight := pixel.s * pixel.s * pixel.v
			var bin := int(pixel.h * 12.0) % 12
			weights[bin] += weight
			sums[bin] += Vector3(pixel.r, pixel.g, pixel.b) * weight
	var best := 0
	for i in 12:
		if weights[i] > weights[best]:
			best = i
	var found := PALE
	# Bone, stone and steel have no hue worth showing.
	if weights[best] > 0.04 * body:
		var mean := sums[best] / weights[best]
		var tone := Color(mean.x, mean.y, mean.z)
		found = Color.from_hsv(tone.h, clampf(tone.s, 0.45, 0.8), 1.0)
	_own[key] = found
	return found


static func _key(frame: Texture2D) -> String:
	if frame is HiTexture:
		return "%s %s" % [(frame as HiTexture).sheet.resource_path, (frame as HiTexture).source]
	if frame is AtlasTexture:
		return "%s %s" % [(frame as AtlasTexture).atlas.resource_path, (frame as AtlasTexture).region]
	return frame.resource_path if frame.resource_path != "" else str(frame.get_instance_id())
