extends SceneTree
## Words that appear letter by letter, and the sounds that last.

var _errors := 0


func _initialize() -> void:
	_go()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FAIL ", what)


func _go() -> void:
	await physics_frame
	var bar: Control = load("res://game/hud.gd").new()
	root.add_child(bar)
	bar.set_process(false)
	bar.say([["por-boss-final", "HE", "You. Came."], ["por-boss-final", "HE", "Back."]])
	for i in 4:
		bar._tell(0.05)
	_check(bar._talk_shown == 4, "a stop after the full stop, %d letters" % bar._talk_shown)
	bar.say([["por-boss-final", "HE", "You. Came. Back."]])
	_check(bar._talk_shown == 4, "a longer line goes on from where it was")
	bar.say([["por-myst-seraph", "SHE", "You. Came. Back. No."]])
	_check(bar._talk_shown == 0, "but not in another mouth")
	var time := 0.0
	while bar.typing() and time < 5:
		bar._tell(0.02)
		time += 0.02
	_check(time > 0.9 and time < 1.5, "twenty letters in %.2f s" % time)
	var left := 0.0
	while not bar._tell(0.02) and left < 9:
		left += 0.02
	_check(absf(left - bar._reading()) < 0.1, "the time to read begins after the last letter: %.2f" % left)
	bar.say([["por-boss-golem", "IT", "Stone. Stone, and stone."]])
	_check(bar.finish() and not bar.typing() and not bar.finish(), "a tap shows all of it, once")
	bar.queue_free()

	var sound: Node = root.get_node("Sound")
	sound.play("guardlaughs")
	var laugh: AudioStreamPlayer = sound._voice["guardlaughs"]
	for event: String in ["hit", "crit", "coin", "sword", "lazer", "plasma", "heal", "error", "chest", "magic", "slime", "bat"]:
		sound.play(event)
	_check(sound._voice.get("guardlaughs") == laugh and laugh.playing, "a shower of blows does not cut off a laugh")
	sound.hush("guardlaughs", 0.0)
	_check(not laugh.playing, "but it can be stopped")
	sound.play("voidwind")
	var wind: AudioStreamPlayer = sound._voice["voidwind"]
	_check(wind.stream.loop, "the wind goes round")
	var going := wind.get_stream_playback()
	sound._last.erase("voidwind")
	sound.play("voidwind")
	_check(wind.get_stream_playback() == going and sound._voice["voidwind"] == wind, "asked again, it does not begin anew")
	sound._held["voidwind"] = Time.get_ticks_msec()
	# The holding is counted by the clock on the wall, and the test runs faster than that.
	OS.delay_msec(20)
	await create_timer(0.8).timeout
	_check(not wind.playing, "left alone, it goes out")
	print("talk: errors=%d" % _errors)
	quit(_errors)
