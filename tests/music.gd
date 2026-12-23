## godot --headless -s tests/music.gd : tracks change on the square behind a filter.
extends SceneTree

const Music := preload("res://game/music.gd")

var _errors := 0
var _f := 0
var _music: Node


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors += 1
		printerr(message)


func _initialize() -> void:
	_music = Music.new()
	_music.set_process(false)
	root.add_child(_music)


## Steps until the track turns into "to"; gives the seconds it took, or -1.
func _until(to: String, limit := 40.0, bars := 4) -> float:
	var t := 0.0
	while t < limit:
		var was: String = _music.track
		var at: float = _music.position_of_current()
		_music.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if _music.track == to and was != to:
			# The change falls where a square (or a bar) of the track being left begins.
			var line: float = Music.Score.bar_length(was) * bars
			var past := fposmod(at + 1.0 / 60.0 - float(Music.Score.TRACKS[was].get("first", 0.0)), line)
			_check(minf(past, line - past) < 0.08, "off the line: %s at %f" % [was, at])
			return t
	return -1.0


func _run(seconds: float) -> void:
	for i in int(seconds * 60):
		_music.step(1.0 / 60.0)


func _sounding() -> int:
	return _music._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing).size()


func _process(_d: float) -> bool:
	_f += 1
	if _f < 3:
		return false
	var Score := Music.Score
	var used := {}
	for mood: String in Music.RANK:
		for biome: String in Score.FIGHT:
			for turn in 3:
				used[Score.pick(mood, biome, turn)] = true
	_check(used.size() == Score.TRACKS.size(), "a track is never played")
	for track: String in Score.TRACKS:
		var stream: AudioStream = load("res://assets/audio/Music/%s.ogg" % track)
		if not Score.is_hymn(track):
			_check(absf(stream.get_length() - Score.square_length(track) * Score.TRACKS[track]["squares"]) < 0.05, "%s: not whole squares" % track)
	_run(5.0)
	_check(_music.track == "drone" and _music.playing().playing, "does not start calm")
	_music.wanted = "fight"
	var took := _until("pulse")
	var square := Score.square_length("drone")
	_check(took >= 0 and took <= square + 0.1, "a rise took %f s" % took)
	_run(0.6)
	var old: int = 1 - _music._now
	_check(_music.fading() and _sounding() == 2, "no change under way")
	_check(_music._decks[old].cutoff_hz < 8000.0 and _music._decks[_music._now].cutoff_hz > 400.0, "filters do not move")
	_run(1.5)
	_check(not _music.fading() and _sounding() == 1, "the change does not end")
	_music.wanted = "calm"
	_run(0.5)
	_music.wanted = "fight"
	_run(20.0)
	_check(_music.track == "pulse", "a short lull changed the music")
	_music.wanted = "calm"
	took = _until("drone")
	_check(took >= Music.SETTLE, "settled after only %f s" % took)
	_check(_music.position_of_current() > square * 0.9, "the calm track started over")
	_run(3.0)
	# A hymn starts from its first moment every time, and can be left on its own squares.
	for visit in 2:
		_music.wanted = "mystic"
		_check(_until("elve") >= 0 and _music.position_of_current() < 0.05, "hymn not from the start")
		_run(20.0)
		_music.wanted = "calm"
		_check(_until("drone") >= 0, "cannot leave a hymn")
		_run(3.0)
	_music.wanted = "boss"
	_check(_until("doom") >= 0, "no boss theme")
	_check(_music.position_of_current() < 0.05, "boss theme not from its opening")
	_run(Score.square_length("doom") * Score.TRACKS["doom"]["squares"] + 1.0)
	_check(_music.track == "doom" and _music.position_of_current() < 2.0, "did not loop: %f" % _music.position_of_current())
	_music.wanted = "victory"
	took = _until("victory", 20.0, 1)
	_check(took >= 0 and took <= Score.bar_length("doom") + 0.1, "victory took %f s" % took)
	_music.muffled = true
	_run(2.0)
	_check(_music._filter.cutoff_hz < 1000.0, "not muffled")
	_music.stop()
	_run(1.0)
	_check(not _music.playing().playing, "plays when off")
	print("music: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true
