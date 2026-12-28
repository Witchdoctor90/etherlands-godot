extends Node
## Plays the pack's effects by event name (data/sounds.csv) and the music (game/music.gd).

## game/meta.gd, loaded late: it needs the SaveGame autoload.
var Meta: GDScript
const VOICES := 10
## Quieter than the rest: heard again and again.
const SOFT := {"step": 0.45, "bosswarn": 0.6}
## The same effect is not restarted within this many milliseconds.
const GAP := 70

var enabled := true
var _files: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _last: Dictionary = {}
const Music := preload("res://game/music.gd")

var score := Music.new()
## The two reasons to muffle the music.
var _in_menu := false
var _hurt := false
var _next := 0
## The player each effect last used: it is cut off before the effect sounds again,
## so that fast shots and steps never pile up.
var _voice: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta = load("res://game/meta.gd")
	_files = preload("res://autoload/data.gd").load_table("sounds")
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -6
		add_child(player)
		_players.append(player)
	add_child(score)
	apply_volume()


func play(event: String) -> void:
	if not _files.has(event):
		push_error("Unknown sound: " + event)
		return
	var now := Time.get_ticks_msec()
	if not enabled or now - int(_last.get(event, -GAP)) < GAP:
		return
	_last[event] = now
	var player: AudioStreamPlayer = _voice.get(event)
	if not player:
		player = _players[_next]
		_next = (_next + 1) % VOICES
		for other: String in _voice.keys():
			if _voice[other] == player:
				_voice.erase(other)
		_voice[event] = player
	player.volume_db = linear_to_db(maxf(float(Meta.setting("master")) * float(Meta.setting("effects")) * float(SOFT.get(event, 1.0)), 0.0001))
	player.stream = load(_files[event]["file"])
	player.play()


## A mood of game/score.gd; the engine takes it up by its own rules.
func mood(of: String, hurt := false, biome := "", turn := 0) -> void:
	score.wanted = of
	score.biome = biome
	score.turn = turn
	_hurt = hurt
	score.muffled = _in_menu or _hurt


func muffle(in_menu: bool) -> void:
	_in_menu = in_menu
	score.muffled = _in_menu or _hurt


func apply_volume() -> void:
	score.level = maxf(float(Meta.setting("master")) * float(Meta.setting("music")) * 0.7, 0.0001)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		AudioServer.set_bus_mute(0, Meta.setting("mute_background"))
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		AudioServer.set_bus_mute(0, false)


func toggle() -> void:
	enabled = not enabled
	if enabled:
		score.enabled = true
	else:
		score.stop()
