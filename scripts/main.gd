extends Control
## Temporary start screen: play, knight animation, test purchase, test rewarded ad.

@onready var _knight: AnimatedSprite2D = %Knight
@onready var _gems: Label = %Gems
@onready var _log: Label = %Log
var _lines: PackedStringArray = []


func _ready() -> void:
	_knight.sprite_frames = SpriteLibrary.frames("02_Heroes", "knight")
	_knight.play(&"idle")
	%Play.pressed.connect(get_tree().change_scene_to_file.bind("res://scenes/game.tscn"))
	%Animate.pressed.connect(_next_animation)
	%Buy.pressed.connect(Store.buy.bind("gems_80"))
	%Ad.pressed.connect(Ads.show_rewarded)
	Store.log_message.connect(_add_line)
	Ads.log_message.connect(_add_line)
	Ads.rewarded.connect(_add_line.bind("reward received"))
	Store.gems_changed.connect(func(total: int) -> void: _gems.text = "Gems: %d" % total)
	_gems.text = "Gems: %d" % Store.gems


func _next_animation() -> void:
	var names := _knight.sprite_frames.get_animation_names()
	var index := (names.find(_knight.animation) + 1) % names.size()
	_knight.play(StringName(names[index]))


func _add_line(text: String) -> void:
	_lines.append(text)
	_log.text = "\n".join(_lines.slice(-6))
