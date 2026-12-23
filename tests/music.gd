## godot --headless -s tests/music.gd : the music engine changes tracks on the beat.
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


## Steps until the mood turns into "to"; gives the seconds it took, or -1.
func _until(to: String, limit := 30.0) -> float:
	var t := 0.0
	while t < limit:
		var was: String = _music.mood
		var at: float = _music.position_of_current()
		_music.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if _music.mood == to and was != to:
			# The change falls on a beat of the track being left.
			_check(Music.beat_of(was, at + 1.0 / 60.0) != Music.beat_of(was, at - 1.0 / 60.0), "off the beat: %s at %f" % [was, at])
			return t
	return -1.0


func _run(seconds: float) -> void:
	for i in int(seconds * 60):
		_music.step(1.0 / 60.0)


func _process(_d: float) -> bool:
	_f += 1
	if _f < 3:
		return false
	for mood: String in Music.Score.TRACKS:
		var track: Dictionary = Music.Score.TRACKS[mood]
		var bars: Array = track["bars"]
		_check(int(track["to"]) > int(track["from"]) + 16 and int(track["to"]) < bars.size(), mood + ": loop range")
		_check(load("res://assets/audio/Music/%s.ogg" % track["file"]).get_length() > bars[bars.size() - 1] - 1.0, mood + ": bars run past the file")
	_run(5.0)
	_check(_music.mood == "calm" and _music.playing().playing, "does not start calm")
	_music.wanted = "fight"
	var took := _until("fight")
	_check(took >= 0 and took < 1.0, "a rise took %f s" % took)
	_check(_music.fading(), "no crossfade")
	_run(20.0)
	_check(not _music.fading() and _music._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing).size() == 1, "the old track plays on")
	_music.wanted = "calm"
	_run(0.5)
	_music.wanted = "fight"
	_run(3.0)
	_check(_music.mood == "fight", "a short lull changed the music")
	_music.wanted = "calm"
	took = _until("calm")
	_check(took >= Music.SETTLE, "settled after only %f s" % took)
	_run(6.0)
	_music.wanted = "fight"
	_until("fight")
	_check(_music.position_of_current() > 15.0, "the fight track started over")
	_run(6.0)
	_music.wanted = "boss"
	_check(_until("boss") >= 0, "no boss theme")
	_check(is_equal_approx(_music.position_of_current(), Music.bars("boss")[Music.Score.TRACKS["boss"]["from"]]), "boss theme not from its opening")
	# To the end of the loop: it goes round, not out.
	var end: float = Music.bars("boss")[Music.Score.TRACKS["boss"]["to"]]
	_run(end - _music.position_of_current() + 1.0)
	_check(_music.mood == "boss" and _music.position_of_current() < 40.0, "did not loop: %f" % _music.position_of_current())
	_music.muffled = true
	_run(2.0)
	_check(_music._filter.cutoff_hz < 1000.0, "not muffled")
	_music.stop()
	_run(1.0)
	_check(not _music.playing().playing, "plays when off")
	print("music: errors=%d" % _errors)
	quit(1 if _errors else 0)
	return true
