extends Control
## Draft screen built from ui/screens.json; real layouts replace these one by one.

signal chosen(action: String)


func setup(data: Dictionary, values: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.07, 0.06, 0.11, 0.88 if data["popup"] else 1.0)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	if not data["popup"]:
		_backdrop(data["title"])
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_label(column, String(data["title"]).format(values).to_upper(), 18, Color(0.35, 0.95, 0.95))
	var sprite: String = data["sprite"]
	if sprite == "hero":
		sprite = preload("res://game/skins.gd").face(SaveGame.data["hero"])
	if SpriteLibrary.has(sprite):
		column.add_child(_picture(sprite))
	for line: String in data["lines"]:
		_label(column, line.format(values), 10, Color.WHITE)
	var buttons := HFlowContainer.new()
	buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	column.add_child(buttons)
	for entry: Array in data["buttons"]:
		var button := Button.new()
		button.text = entry[0]
		var small: bool = data["buttons"].size() > 20
		button.custom_minimum_size = Vector2(0, 14) if small else Vector2(92, 26)
		button.add_theme_font_size_override("font_size", 7 if small else 10)
		button.pressed.connect(func() -> void: chosen.emit(entry[1]))
		buttons.add_child(button)


## Three layers of a biome's background, a different biome for each screen.
func _backdrop(title: String) -> void:
	var biomes: Array = Data.biomes.keys()
	var biome: String = biomes[absi(title.hash()) % biomes.size()]
	for layer: String in ["far", "mid", "near"]:
		var picture := TextureRect.new()
		picture.texture = SpriteLibrary.frame("bg-%s-%s" % [biome, layer])
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.modulate = Color(0.55, 0.55, 0.6)
		add_child(picture)


func _label(parent: Node, text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _picture(id: String) -> Control:
	var holder := TextureRect.new()
	holder.texture = SpriteLibrary.frame(id)
	holder.custom_minimum_size = Vector2(48, 48)
	holder.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	holder.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return holder
