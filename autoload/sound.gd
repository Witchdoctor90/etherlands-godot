extends Node
## Plays the pack's effects by event name (data/sounds.csv) and the music (game/music.gd).

## game/meta.gd, loaded late: it needs the SaveGame autoload.
var Meta: GDScript
const VOICES := 10
## Quieter than the rest: heard again and again.
const SOFT := {"step": 0.45, "bosswarn": 0.6}
## The same effect is not restarted within this many milliseconds.
const GAP := 70
## Said in more than one way: how many files there are, the first with the plain name, then name2, name3.
const TAKES := {"guardvoice": 3, "guardslam": 2, "bonehand": 2}
## How far the pitch wanders from one time to the next, so that what is heard often never sounds stamped.
const WANDER := {"guardvoice": 0.07, "seraphvoice": 0.05, "guardlaugh": 0.03, "guardslam": 0.05, "guardstrike": 0.04, "bonehand": 0.08,
	"bonebreak": 0.08, "eyeopen": 0.06, "heartbeat": 0.02}
## These last: they have players of their own, and no shower of blows cuts them off.
const LASTING: Array[String] = ["guardlaugh", "guardlaughs", "guardlaughlast", "guardwhisper", "guardscream", "guardrise", "guardsink", "guarddeath",
	"riftopen", "belllow", "voidwind"]
const LASTING_VOICES := 4
## These go round without a seam. Each play() holds them for so many seconds, and one that comes in time only
## holds them on: whoever stops asking lets them go out.
const HELD := {"voidwind": 3.0}
## How long hush() takes when nothing else is said.
const HUSHED := 0.18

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
## Players of the lasting ones, and those of HELD that are on: the sound -> when it goes out.
var _lasting: Array[AudioStreamPlayer] = []
var _held: Dictionary = {}
## What is going out: the player -> its fade.
var _fading: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta = load("res://game/meta.gd")
	_files = preload("res://autoload/data.gd").load_table("sounds")
	for i in VOICES + LASTING_VOICES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -6
		add_child(player)
		(_players if i < VOICES else _lasting).append(player)
	add_child(score)
	apply_volume()


## pitch bends it as a whole: 0.8 is lower and slower.
func play(event: String, pitch := 1.0) -> void:
	if not _files.has(event):
		push_error("Unknown sound: " + event)
		return
	var now := Time.get_ticks_msec()
	if not enabled or now - int(_last.get(event, -GAP)) < GAP:
		return
	_last[event] = now
	if HELD.has(event):
		var on: bool = _held.has(event) and _voice.has(event) and _voice[event].playing
		_held[event] = now + int(HELD[event] * 1000)
		if on:
			_voice[event].pitch_scale = maxf(pitch, 0.05)
			return
	var player := _player_for(event)
	var take := randi() % int(TAKES.get(event, 1))
	player.stream = load(_files[event if take == 0 else event + str(take + 1)]["file"])
	if HELD.has(event):
		player.stream.loop = true
	var wander: float = WANDER.get(event, 0.0)
	player.pitch_scale = maxf(pitch * randf_range(1.0 - wander, 1.0 + wander), 0.05)
	player.volume_db = _loud(event)
	player.play()


## It stops, but not with a click. 0 seconds is a cut.
func hush(event: String, seconds := HUSHED) -> void:
	_held.erase(event)
	var player: AudioStreamPlayer = _voice.get(event)
	if not player or not player.playing:
		return
	if seconds <= 0:
		player.stop()
		return
	if _fading.has(player):
		return
	var fade := create_tween()
	_fading[player] = fade
	fade.tween_property(player, "volume_db", player.volume_db - 40.0, seconds)
	fade.tween_callback(func() -> void:
		_fading.erase(player)
		player.stop())


func _process(_delta: float) -> void:
	for event: String in _held.keys():
		if Time.get_ticks_msec() > int(_held[event]):
			hush(event, 0.5)


## The one it used the last time; or else, for what lasts, one that is silent, or the one that has played longest.
func _player_for(event: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = _voice.get(event)
	if not player:
		if event in LASTING:
			player = _lasting[0]
			for one in _lasting:
				if not one.playing:
					player = one
					break
				if one.get_playback_position() > player.get_playback_position():
					player = one
		else:
			player = _players[_next]
			_next = (_next + 1) % VOICES
		for other: String in _voice.keys():
			if _voice[other] == player:
				_voice.erase(other)
				_held.erase(other)
		_voice[event] = player
	if _fading.has(player):
		_fading[player].kill()
		_fading.erase(player)
	return player


func _loud(event: String) -> float:
	return linear_to_db(maxf(float(Meta.setting("master")) * float(Meta.setting("effects")) * float(SOFT.get(event, 1.0)), 0.0001))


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
		for player in _lasting:
			player.stop()
		_held.clear()
