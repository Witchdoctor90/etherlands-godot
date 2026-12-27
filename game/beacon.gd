extends Node2D
## Marks what can be used: a bright contour, light on the floor under it and an arrow over it.
## It hangs on the sprite and follows whatever frame the sprite shows.

const GOLD := Color("ffe45e")
const FLAT := """shader_type canvas_item;
uniform vec4 rim : source_color;
void fragment() { COLOR = vec4(rim.rgb, step(0.5, texture(TEXTURE, UV).a) * rim.a); }"""
const AROUND: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
static var _shader: Shader
static var _pool: GradientTexture2D

var color := GOLD
## Shows the arrow; the word over a thing in reach takes its place.
var pointing := false
## In a fight nothing can be opened: the mark is only a hint then.
var calm := true
var _contour := Node2D.new()
var _time := randf() * TAU


static func dress(sprite: Node2D, tint := GOLD, arrow := false) -> Node2D:
	var mark: Node2D = of(sprite)
	if not mark:
		mark = (load("res://game/beacon.gd") as GDScript).new()
		mark.name = "Beacon"
		mark.show_behind_parent = true
		mark.color = tint
		sprite.set_meta(&"beacon", mark)
		sprite.add_child(mark)
	mark.pointing = arrow
	return mark


static func of(sprite: Node2D) -> Node2D:
	return sprite.get_meta(&"beacon") if sprite.has_meta(&"beacon") else null


static func strip(sprite: Node2D) -> void:
	var mark := of(sprite)
	if mark:
		sprite.remove_meta(&"beacon")
		mark.queue_free()


func _init() -> void:
	add_child(_contour)


func _ready() -> void:
	if not _shader:
		_shader = Shader.new()
		_shader.code = FLAT
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		_pool = GradientTexture2D.new()
		_pool.gradient = fade
		_pool.fill = GradientTexture2D.FILL_RADIAL
		_pool.fill_from = Vector2(0.5, 0.5)
		_pool.fill_to = Vector2(1.0, 0.5)
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	_contour.material = paint
	_contour.draw.connect(_draw_contour)


## The texture on show and where its canvas lies, in the sprite's own measure.
func _shown() -> Array:
	var sprite := get_parent()
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) if sprite is AnimatedSprite2D else sprite.texture
	return [texture, sprite.offset - texture.get_size() / 2.0] if texture else []


func _process(delta: float) -> void:
	_time += delta
	var beat := 0.5 + 0.5 * sin(_time * 4.0)
	(_contour.material as ShaderMaterial).set_shader_parameter("rim", Color(color.lerp(Color.WHITE, 0.45 * beat), 1.0 if calm else 0.45))
	_contour.queue_redraw()
	queue_redraw()


func _draw_contour() -> void:
	var shown := _shown()
	if shown.is_empty():
		return
	for step in AROUND:
		_contour.draw_texture(shown[0], shown[1] + step / get_parent().scale)


func _draw() -> void:
	var shown := _shown()
	if shown.is_empty():
		return
	var size: Vector2 = shown[0].get_size()
	var beat := 0.5 + 0.5 * sin(_time * 4.0)
	var foot: Vector2 = shown[1] + Vector2(size.x / 2.0, size.y - 1.0)
	var wide := size.x * (0.85 + 0.12 * beat) + 4.0
	draw_texture_rect(_pool, Rect2(foot - Vector2(wide, wide * 0.55), Vector2(wide, wide * 0.55) * 2.0), false, Color(color, (0.5 + 0.2 * beat) if calm else 0.2))
	if pointing and calm:
		# Always the same size, however large the thing is drawn.
		var scale: Vector2 = get_parent().scale
		var arrow := SpriteLibrary.frame("fb-pointer", int(_time * 8.0) % 6)
		var area := arrow.get_size() / scale
		draw_texture_rect(arrow, Rect2(shown[1] + Vector2(size.x / 2.0 - area.x / 2.0, -area.y - (2.0 + 2.0 * beat) / scale.y), area), false)
