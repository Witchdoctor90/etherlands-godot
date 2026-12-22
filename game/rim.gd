extends RefCounted
## Puts the contour of rim.gdshader on an animated sprite.

const SHADER := preload("res://game/rim.gdshader")
const FOE := Color(1.0, 0.42, 0.36)
## The hero's aura when the weapon in hand has no element.
const HERO := Color(0.5, 0.85, 1.0)


static func dress(sprite: AnimatedSprite2D, color: Color, living := false) -> void:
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
				material.set_shader_parameter("cell", float(frame.get_width()))
	sprite.animation_changed.connect(fit)
	sprite.sprite_frames_changed.connect(fit)
	fit.call()
