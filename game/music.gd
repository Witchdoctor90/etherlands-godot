extends Node
## The music engine. One mood at a time picks one track, and tracks only change where a
## square (four bars) of the playing one begins. The change is a DJ's: over two beats the
## old track closes behind a low-pass filter while the new one opens out of it.

const Score := preload("res://game/score.gd")
const RANK := {"calm": 0, "mystic": 1, "lost": 1, "altar": 1, "summit": 1, "fight": 2,
	"heavy": 3, "boss": 4, "rage": 5, "final": 5, "victory": 6, "defeat": 6}
## The end of a run does not wait for the square: the next bar will do.
const ON_BAR: Array[String] = ["victory", "defeat"]
## These always begin from the top, as the hymns do.
const FROM_THE_TOP: Array[String] = ["boss", "rage", "final", "victory", "defeat"]
## Seconds the fighting has to be over before the music settles.
const SETTLE := 1.5
const FADE_BEATS := 2.0
const OPEN_CUTOFF := 20000.0
const MUFFLED_CUTOFF := 900.0
## The filter's ends during a change.
const WIDE_CUTOFF := 16000.0
const SHUT_CUTOFF := 200.0
const BUS := "Music"

var wanted := "calm"
var biome := ""
## Which of a mood's tracks to take where there are several: the floor of the run.
var turn := 0
var mood := ""
var track := ""
## Linear loudness from the settings.
var level := 1.0
var enabled := true
## Heard through a wall: a menu over the run, or a hero about to fall.
var muffled := false

var _players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _tracks := ["", ""]
var _at := [0.0, 0.0]
var _now := 0
## Seconds of the change under way that have gone by, or -1.
var _fade := -1.0
var _fade_time := 0.0
var _lower_for := 0.0
var _bar := 0
## Track to the square it is taken up from.
var _resume := {}
var _filter := AudioEffectLowPassFilter.new()
## Each player's own filter, open and off except during a change.
var _decks: Array[AudioEffectLowPassFilter] = []


func _ready() -> void:
	_filter = _bus(BUS, "Master", _filter)
	_filter.cutoff_hz = OPEN_CUTOFF
	for i in 2:
		var filter := AudioEffectLowPassFilter.new()
		filter.db = AudioEffectFilter.FILTER_24DB
		_decks.append(_bus("Deck%d" % i, BUS, filter))
		_players[i].bus = "Deck%d" % i
		add_child(_players[i])
		_open(i)


## The bus of this name with its filter, made if this is the first engine.
func _bus(of: String, into: String, filter: AudioEffectLowPassFilter) -> AudioEffectLowPassFilter:
	var bus := AudioServer.get_bus_index(of)
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, of)
		AudioServer.set_bus_send(bus, into)
		AudioServer.add_bus_effect(bus, filter)
	return AudioServer.get_bus_effect(bus, 0)


func _open(deck: int) -> void:
	_decks[deck].cutoff_hz = WIDE_CUTOFF
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Deck%d" % deck), 0, false)


func _shut(deck: int, cutoff: float) -> void:
	_decks[deck].cutoff_hz = cutoff
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Deck%d" % deck), 0, true)


func playing() -> AudioStreamPlayer:
	return _players[_now]


func position_of_current() -> float:
	return _at[_now]


func fading() -> bool:
	return _fade >= 0.0


func stop() -> void:
	enabled = false
	for i in 2:
		_players[i].stop()
		_open(i)
	mood = ""
	track = ""
	_fade = -1.0


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_filter.cutoff_hz = exp(move_toward(log(_filter.cutoff_hz), log(MUFFLED_CUTOFF if muffled else OPEN_CUTOFF), delta * 8.0))
	if not enabled:
		return
	for i in 2:
		if _players[i].playing:
			_advance(i, delta)
	if mood == "":
		mood = wanted
		_start(Score.pick(wanted, biome, turn), 0.0)
		_apply()
		return
	var next := Score.pick(wanted, biome, turn)
	_lower_for = _lower_for + delta if next != track and RANK[wanted] <= RANK[mood] else 0.0
	var bar := _bar_at(track, _at[_now])
	# A step forward, or round the loop: the clock's corrections may sway across a line.
	var crossed := bar == _bar + 1 or bar < _bar - 1
	if crossed:
		_bar = bar
	if fading():
		_fade += delta
		if _fade >= _fade_time:
			_players[1 - _now].stop()
			_open(0)
			_open(1)
			_fade = -1.0
			_lower_for = 0.0
	elif next == track:
		mood = wanted
	elif crossed and (posmod(bar, 4) == 0 or wanted in ON_BAR) and (RANK[wanted] > RANK[mood] or _lower_for >= SETTLE):
		_change(next)
	_apply()


static func _bar_at(of: String, at: float) -> int:
	return floori((at - float(Score.TRACKS[of].get("first", 0.0))) / Score.bar_length(of))


func _advance(i: int, delta: float) -> void:
	var total: float = _players[i].stream.get_length()
	_at[i] += delta
	# The player's own clock corrects ours, a little at a time: one that stands still
	# must not hold ours back.
	var real := _players[i].get_playback_position() + AudioServer.get_time_since_last_mix()
	var off := wrapf(real - _at[i], -total / 2.0, total / 2.0)
	if absf(off) < 0.2:
		_at[i] += off * 0.02
	_at[i] = fposmod(_at[i], total)


func _change(to: String) -> void:
	if not Score.is_hymn(track):
		_resume[track] = posmod(floori(_bar / 4.0) + 1, int(Score.TRACKS[track]["squares"]))
	mood = wanted
	_now = 1 - _now
	_fade = 0.0
	_fade_time = FADE_BEATS * Score.bar_length(to) / 4.0
	var from := 0.0
	if not Score.is_hymn(to) and not wanted in FROM_THE_TOP:
		from = _resume.get(to, 0) * Score.square_length(to)
	_start(to, from)


func _start(of: String, from: float) -> void:
	track = of
	_tracks[_now] = of
	var stream: AudioStreamOggVorbis = load("res://assets/audio/Music/%s.ogg" % of)
	stream.loop = true
	var player := _players[_now]
	player.stream = stream
	player.volume_db = -80
	player.play(from)
	_at[_now] = from
	_bar = _bar_at(of, from + 0.001)


## Sets the loudness and, during a change, sweeps one filter shut and the other open.
func _apply() -> void:
	var share := clampf(_fade / _fade_time, 0.0, 1.0) if fading() else 1.0
	if fading():
		_shut(1 - _now, WIDE_CUTOFF * pow(SHUT_CUTOFF / WIDE_CUTOFF, share))
		_shut(_now, SHUT_CUTOFF * pow(WIDE_CUTOFF / SHUT_CUTOFF, share))
	_players[_now].volume_db = linear_to_db(maxf(level * pow(sin(share * PI / 2), 0.7), 0.0001))
	_players[1 - _now].volume_db = linear_to_db(maxf(level * pow(maxf(cos(share * PI / 2), 0.0), 0.7), 0.0001))
