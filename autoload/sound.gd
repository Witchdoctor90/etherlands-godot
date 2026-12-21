extends Node
## Plays the pack's effects by event name (data/sounds.csv) and one looping music track.

## game/meta.gd, loaded late: it needs the SaveGame autoload.
var Meta: GDScript
const VOICES := 10
## The same effect is not restarted within this many milliseconds.
const GAP := 70

var enabled := true
var _files: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _last: Dictionary = {}
var _music := AudioStreamPlayer.new()
var _track := ""
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta = load("res://game/meta.gd")
	_files = preload("res://autoload/data.gd").load_table("sounds")
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -6
		add_child(player)
		_players.append(player)
	_music.volume_db = -12
	add_child(_music)


func play(event: String) -> void:
	if not _files.has(event):
		push_error("Unknown sound: " + event)
		return
	var now := Time.get_ticks_msec()
	if not enabled or now - int(_last.get(event, -GAP)) < GAP:
		return
	_last[event] = now
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.volume_db = linear_to_db(maxf(float(Meta.setting("master")) * float(Meta.setting("effects")), 0.0001))
	player.stream = load(_files[event]["file"])
	player.play()


func music(track: String) -> void:
	if track == _track:
		return
	_track = track
	var stream: AudioStreamOggVorbis = load("res://assets/audio/Music/%s.ogg" % track)
	stream.loop = true
	_music.stream = stream
	apply_volume()
	if enabled:
		_music.play()


func apply_volume() -> void:
	_music.volume_db = linear_to_db(maxf(float(Meta.setting("master")) * float(Meta.setting("music")) * 0.7, 0.0001))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		AudioServer.set_bus_mute(0, Meta.setting("mute_background"))
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		AudioServer.set_bus_mute(0, false)


func toggle() -> void:
	enabled = not enabled
	if enabled:
		_music.play()
	else:
		_music.stop()
