extends Node
## The music engine: one mood at a time ("calm", "fight", "heavy", "boss"), each with its
## own track, and every change made on a beat of the one that is playing. A rise in
## danger is taken at the next beat, a fall waits for the next bar and fades longer, and
## a track left behind is later taken up where it was.

const Score := preload("res://game/score.gd")
const RANK := {"calm": 0, "fight": 1, "heavy": 2, "boss": 3}
## Seconds the fighting has to be over before the music settles.
const SETTLE := 1.5
const OPEN_CUTOFF := 20000.0
const MUFFLED_CUTOFF := 900.0
const BUS := "Music"

var wanted := "calm"
var mood := ""
## Linear loudness from the settings.
var level := 1.0
var enabled := true
## Heard through a wall: a menu over the run, or a hero about to fall.
var muffled := false

var _players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _at := [0.0, 0.0]
var _now := 0
var _fade := 0.0
var _fade_time := 0.0
var _lower_for := 0.0
var _beat := -1
## Mood to the bar it is taken up from.
var _resume := {}
var _filter := AudioEffectLowPassFilter.new()


func _ready() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.add_bus_effect(bus, _filter)
	_filter = AudioServer.get_bus_effect(bus, 0)
	_filter.cutoff_hz = OPEN_CUTOFF
	for player in _players:
		player.bus = BUS
		add_child(player)


static func bars(of: String) -> Array:
	return Score.TRACKS[of]["bars"]


## Where the beats fall: four to a bar, between the measured bar lines.
static func beat_of(of: String, time: float) -> int:
	var lines := bars(of)
	var bar := clampi(lines.bsearch(time, false) - 1, 0, lines.size() - 2)
	var share: float = (time - lines[bar]) / (lines[bar + 1] - lines[bar])
	return bar * 4 + clampi(int(share * 4.0), 0, 3)


static func bar_length(of: String) -> float:
	var lines := bars(of)
	return (lines[lines.size() - 1] - lines[0]) / (lines.size() - 1)


func playing() -> AudioStreamPlayer:
	return _players[_now]


func position_of_current() -> float:
	return _at[_now]


func fading() -> bool:
	return _fade_time > 0.0


func stop() -> void:
	enabled = false
	for player in _players:
		player.stop()
	mood = ""
	_fade_time = 0.0


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_filter.cutoff_hz = exp(move_toward(log(_filter.cutoff_hz), log(MUFFLED_CUTOFF if muffled else OPEN_CUTOFF), delta * 8.0))
	if not enabled:
		return
	for i in 2:
		if _players[i].playing:
			_at[i] += delta
			# The player's own clock corrects ours while the two agree.
			var real := _players[i].get_playback_position() + AudioServer.get_time_since_last_mix()
			if absf(real - _at[i]) < 0.2:
				# A little at a time: a clock that stands still must not hold ours back.
				_at[i] += (real - _at[i]) * 0.02
	if mood == "":
		_start(wanted, 0)
		_apply()
		return
	if fading():
		_fade += delta
		if _fade >= _fade_time:
			_players[1 - _now].stop()
			_fade_time = 0.0
	_lower_for = _lower_for + delta if RANK[wanted] < RANK[mood] else 0.0
	var beat := beat_of(mood, _at[_now])
	var on_beat := beat != _beat
	_beat = beat
	if on_beat and not fading():
		var on_bar := beat % 4 == 0
		if RANK[wanted] > RANK[mood]:
			_change(wanted, bar_length(mood))
		elif RANK[wanted] < RANK[mood] and on_bar and _lower_for >= SETTLE:
			_change(wanted, bar_length(mood) * 2)
		elif on_bar and beat / 4 >= int(Score.TRACKS[mood]["to"]):
			_resume.erase(mood)
			_change(mood, bar_length(mood))
	_apply()


func _change(to: String, seconds: float) -> void:
	var track: Dictionary = Score.TRACKS[mood]
	# Taken up later from the last full phrase.
	var bar := beat_of(mood, _at[_now]) / 4
	if to != mood:
		var phrase := bar - posmod(bar - int(track["from"]), 4)
		_resume[mood] = phrase if phrase >= int(track["from"]) and phrase < int(track["to"]) - 4 else int(track["from"])
	_now = 1 - _now
	_fade = 0.0
	_fade_time = seconds
	# A boss always meets the hero with the opening of its theme.
	_start(to, int(Score.TRACKS[to]["from"]) if to == "boss" else int(_resume.get(to, Score.TRACKS[to]["from"])))


func _start(of: String, bar: int) -> void:
	mood = of
	var stream: AudioStreamOggVorbis = load("res://assets/audio/Music/%s.ogg" % Score.TRACKS[of]["file"])
	stream.loop = true
	var from: float = bars(of)[bar] if bar > 0 else 0.0
	var player := _players[_now]
	player.stream = stream
	player.volume_db = -80
	player.play(from)
	_at[_now] = from
	_beat = beat_of(of, from)


## Two tracks share the loudness evenly while one takes over from the other.
func _apply() -> void:
	var share := clampf(_fade / _fade_time, 0.0, 1.0) if fading() else 1.0
	_players[_now].volume_db = linear_to_db(maxf(level * sin(share * PI / 2), 0.0001))
	_players[1 - _now].volume_db = linear_to_db(maxf(level * cos(share * PI / 2), 0.0001))
