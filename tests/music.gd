## godot --headless -s tests/music.gd : the state machine of the music.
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


## Steps until the track turns into "to"; gives the seconds it took, or -1. The change
## has to fall on a line of the track being left: a bar, or a beat.
func _until(to: String, beats := 4, limit := 20.0) -> float:
	var t := 0.0
	while t < limit:
		var was: String = _music.track
		var at: float = _music.position_of_current()
		_music.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if _music.track == to and was != to:
			var line: float = Music.Score.bar_length(was) / 4.0 * beats
			var past := fposmod(at + 1.0 / 60.0 - float(Music.Score.TRACKS[was].get("first", 0.0)), line)
			_check(minf(past, line - past) < 0.08, "off the line: %s at %f" % [was, at])
			return t
	return -1.0


func _run(seconds: float) -> void:
	for i in int(seconds * 60):
		_music.step(1.0 / 60.0)


func _sounding() -> int:
	return _music._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing).size()


## Asks for a mood and checks the track, the wait and the length of the change.
func _go(mood: String, track: String, on: int, least: float, beats: int) -> void:
	_music.wanted = mood
	var took := _until(track, on)
	var bar := Music.Score.bar_length(_music.track)
	_check(took >= least, "%s came after only %f s" % [mood, took])
	_check(took >= 0 and took <= least + bar / 4.0 * on + 0.15, "%s took %f s" % [mood, took])
	_check(absf(_music._fade_time - bar / 4.0 * beats) < 0.01, "%s fades %f s" % [mood, _music._fade_time])
	_run(_music._fade_time + 0.2)
	_check(not _music.fading() and _sounding() == 1, mood + ": the change does not end")


func _process(_d: float) -> bool:
	_f += 1
	if _f < 3:
		return false
	var Score := Music.Score
	var used := {}
	for mood: String in Music.KIND:
		for biome: String in Score.FIGHT:
			for turn in 2:
				used[Score.pick(mood, biome, turn)] = true
	_check(used.size() == Score.TRACKS.size(), "a track is never played")
	for track: String in Score.TRACKS:
		var stream: AudioStream = load("res://assets/audio/Music/%s.ogg" % track)
		if not Score.is_hymn(track):
			_check(absf(stream.get_length() - Score.square_length(track) * Score.TRACKS[track]["squares"]) < 0.05, "%s: not whole squares" % track)
	_music.wanted = "menu"
	_run(5.0)
	_check(_music.track == "drone" and _music.playing().playing, "the menu has no track")
	_go("calm", "unresolved", 4, 0.0, 4)
	_go("fight", "pulse", 4, 0.0, 2)
	# A crowd that comes and goes does not shake the music.
	for i in 6:
		_music.wanted = "heavy"
		_run(0.4)
		_music.wanted = "fight"
		_run(0.4)
	_check(_music.track == "pulse", "a flicker changed the music")
	_go("heavy", "chip", 4, 0.75, 2)
	_go("fight", "pulse", 4, 4.0, 4)
	_go("calm", "unresolved", 4, 2.5, 8)
	_check(_music.position_of_current() > Score.square_length("unresolved") * 0.9, "the quiet track started over")
	# A wondrous room breaks in on the next beat, its hymn from the start.
	for visit in 2:
		_music.wanted = "mystic"
		var took := _until("elve", 1)
		_check(took >= 0 and took <= Score.bar_length("unresolved") / 4.0 + 0.05, "the hymn took %f s" % took)
		_check(_music.position_of_current() < 0.05, "hymn not from the start")
		_run(8.0)
		_go("calm", "unresolved", 4, 0.5, 8)
	# A fight that starts while the music is still settling does not wait for it.
	_go("fight", "pulse", 4, 0.0, 2)
	_music.wanted = "calm"
	_until("unresolved")
	_music.wanted = "fight"
	var cut := _until("pulse")
	_check(cut >= 0 and cut < Score.bar_length("unresolved") * 2.0 and _sounding() == 2, "a rise waited %f s" % cut)
	_run(3.0)
	_go("boss", "doom", 4, 0.0, 1)
	_check(_music.position_of_current() < _music._fade_time + 2.0, "boss theme not from its opening")
	_run(Score.square_length("doom") * Score.TRACKS["doom"]["squares"])
	_check(_music.track == "doom", "did not loop")
	_go("victory", "victory", 4, 0.0, 2)
	_go("menu", "drone", 4, 0.0, 4)
	_music.muffled = true
	_run(2.0)
	_check(_music._filter.cutoff_hz < 1000.0, "not muffled")
	_music.stop()
	_run(1.0)
	_check(not _music.playing().playing, "plays when off")
	print("music: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true
