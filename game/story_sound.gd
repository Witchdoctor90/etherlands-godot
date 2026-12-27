extends Node
## What the story sounds like: the narrator, the effects of each page and one long piece of music
## that the pages are cut to (tools/story_audio.py). It lives beside the story, not in it, so that
## the last stroke of the music can ring on in the hall.

const PATH := "res://assets/audio/Story/%s.ogg"
## Loudness of the music alone and under a word, and of the effects.
const MUSIC := 1.0
const UNDER := 0.27
const EFFECTS := 0.55
## Further than this from its place in the music a page has it taken up there.
const LOST := 1.0
const CROSS := 0.5

var _voice := AudioStreamPlayer.new()
var _fx: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _music: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _fx_now := 0
var _music_now := 0
## 0..1, what each one is faded to.
var _fx_fade := [1.0, 1.0]
var _fx_gain := [EFFECTS, EFFECTS]
var _cross := 1.0
var _wait := -1.0
var _line := ""
var _bow := 1.0
var _out := 1.0
## Seconds of the closing fade, or -1 while the story goes on.
var _closing := -1.0
var _hold := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for player: AudioStreamPlayer in [_voice] + _fx + _music:
		add_child(player)
	_music[0].stream = load(PATH % "music")
	_music[1].stream = _music[0].stream
	Sound.score.hushed = true
	_apply()


## "leapt": the player turned the page, so what belongs to the old one is cut short.
func page(data: Dictionary, leapt: bool) -> void:
	_voice.stop()
	_wait = -1.0
	_line = ""
	if not Sound.enabled:
		return
	if data.has("voice"):
		_line = PATH % data["id"]
		_wait = float(data["voice"])
	if leapt:
		_fx_fade[_fx_now] = 0.0
	_fx_now = 1 - _fx_now
	_fx_fade[_fx_now] = 1.0
	_fx_gain[_fx_now] = EFFECTS * float(data.get("loud", 1.0))
	_fx[_fx_now].stream = load(PATH % (String(data["id"]) + "-fx"))
	_apply()
	_fx[_fx_now].play()
	var place: float = data["music"]
	var player := _music[_music_now]
	if not player.playing:
		player.play(place)
	elif absf(player.get_playback_position() - place) > LOST:
		_music_now = 1 - _music_now
		_cross = 0.0
		_apply()
		_music[_music_now].play(place)


## The end of the story: at once on a skip, or in the time the last stroke needs to die away.
func close(slowly: bool) -> void:
	if _closing >= 0.0:
		return
	_wait = -1.0
	if slowly and Sound.enabled:
		_fx_now = 1 - _fx_now
		_fx_fade[_fx_now] = 1.0
		_fx_gain[_fx_now] = EFFECTS
		_fx[_fx_now].stream = load(PATH % "dive")
		_apply()
		_fx[_fx_now].play()
	_closing = 2.5 if slowly else 0.4
	_hold = 1.6 if slowly else 0.0


func speaking() -> bool:
	return _voice.playing


func _process(delta: float) -> void:
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			_voice.stream = load(_line)
			_voice.play()
	_bow = move_toward(_bow, UNDER if _voice.playing or _wait >= 0.0 and _wait < 0.2 else 1.0, delta * 2.5)
	_cross = move_toward(_cross, 1.0, delta / CROSS)
	if _closing >= 0.0:
		_hold -= delta
		if _hold <= 0.0:
			if _out == 1.0:
				Sound.score.hushed = false
			_out = move_toward(_out, 0.0, delta / _closing)
			if _out <= 0.0:
				queue_free()
	_apply()
	if _cross >= 1.0:
		_music[1 - _music_now].stop()
	for i in 2:
		if i != _fx_now and _fx_fade[i] < 1.0 and _fx[i].playing:
			_fx_fade[i] = -1.0
			_fx[i].stop()


func _apply() -> void:
	var master := float(Sound.Meta.setting("master")) * _out
	_voice.volume_db = _db(master * float(Sound.Meta.setting("voice")))
	for i in 2:
		_fx[i].volume_db = _db(master * float(Sound.Meta.setting("effects")) * _fx_gain[i] * maxf(_fx_fade[i], 0.0))
		var share := sin(_cross * PI / 2) if i == _music_now else cos(_cross * PI / 2)
		_music[i].volume_db = _db(master * float(Sound.Meta.setting("music")) * MUSIC * _bow * share)


static func _db(loud: float) -> float:
	return linear_to_db(clampf(loud, 0.0001, 1.0))
