extends Node
## The end of a run: the way to the guard, the hall of the Heart and all that the guard does to the
## game itself. The run steps it first; while it returns true the hall stands still.

const Guard := preload("res://game/guard.gd")
const Omen := preload("res://game/omen.gd")
const Curtain := preload("res://game/curtain.gd")
const Slope := preload("res://game/slope.gd")
const Dial := preload("res://game/dial.gd")
const Toll := preload("res://game/toll.gd")
const Limb := preload("res://game/limb.gd")
const Corridor := preload("res://game/corridor.gd")
const SideWorld := preload("res://game/side_world.gd")
const FallWorld := preload("res://game/fall_world.gd")
const Meta := preload("res://game/meta.gd")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")

const HEALTH := 1.95
## Shares of the health at which the scenes come.
const FORMS: Array[float] = [0.75, 0.5, 0.25]
const SQUEEZE_AT := 0.63
const BREAK_AT := 0.38
## Near the end he cuts the fight to pieces, once.
const SPLICE_AT := 0.12
const SQUEEZE_TIME := 17.0
## What is left of the small place while its bones close in: the hole of each frame of fx-dim-frame.
const HOLES: Array[Rect2] = [Rect2(21, 31, 452, 220), Rect2(40, 38, 400, 206), Rect2(54, 42, 372, 195), Rect2(62, 52, 356, 185),
	Rect2(78, 60, 324, 170), Rect2(92, 62, 296, 161), Rect2(103, 74, 274, 141), Rect2(116, 74, 248, 134)]
const REWOUND := 2.5
## The rules change there, and nobody has learnt them yet: his blows weigh less.
const ELSEWHERE := 0.45
const REWIND := 0.6
const SPOTS := 8
## The hands and eyes that come while he is away, form by form; each time the next set.
const LIMBS: Array = [
	[["hand", "rift", "hand"], ["hand", "hand", "eye"]],
	[["hand", "arm", "eye"], ["arm", "hand", "rift"]],
	[["arm", "reach", "eye", "hand"], ["talon", "arm", "rift"]],
	[["talon", "arm", "eye", "reach"], ["reach", "talon", "rift", "arm"]],
]
## Those of his small place: there he is the place itself.
const LIMBS_WITHIN := ["eye", "hand", "hand"]
const NAME := "Guard of the Heart"
const SERAPH := "THE SERAPH"

var run: Node
var guard: Node2D
## The hero is burnt at the first meeting: nothing brings them back.
var burning := false
## The fight has begun, and he has a name and a bar.
var unveiled := false
## A scene covers the hall: the HUD keeps only the words.
var hides_hud := false
## "": whole; "broken"; and since when, for the pieces of the HUD.
var hud := ""
var hud_time := 0.0
## Beats of the scene on: [seconds, enter, each frame, freezes the hall].
var _beats: Array = []
var _beat_left := 0.0
var _beat_time := 0.0
var _beat: Array = []
var _world: Node2D
var _after := Callable()
var _view := Control.new()
var _arena := AnimatedSprite2D.new()
var _back := Node2D.new()
var _omens: Array = []
var _curtains: Array = []
var _limbs: Array = []
var _limb_sets := 0
## The last seconds of the hero and the guard, for rewinding: [place, health, health of the guard, facing].
var _trace: Array = []
var _echo: Array = []
var _echo_time := -1.0
var _echo_due := 0.0
var _walked: Array = []
var _walk_wait := 0.0
var _marks: Array = []
var _marks_time := 0.0
var _squeeze := -1.0
var _squeezed := false
var _broken := false
var _spliced := false
var _splicing := false
## A picture over the whole screen: [sprite, time it began, over it the hero's own strip].
var _scene: Array = []
var _scene_time := 0.0
var _scene_loop := false
var _cards: Array = []
var _picked := -1
var _cards_time := 0.0
var _frame_time := -1.0
var _frame_kind := ""
var _flash := 0.0
var _flash_color := Color.WHITE
var _dark := 0.0
var _rewinding := -1.0
var _shade: AnimatedSprite2D
var _phase := 0
var _time := 0.0


# --- memory of the tries ---

static func memory() -> Dictionary:
	if not SaveGame.data.has("guard"):
		SaveGame.data["guard"] = {}
	return SaveGame.data["guard"]


static func gifted() -> bool:
	return memory().get("gift", false)


## True while the seraph waits in the hall with something to give.
static func seraph_waits() -> bool:
	return memory().get("met", false) and not gifted()


static func seen(what: String) -> bool:
	return what in memory().get("seen", [])


static func see(what: String) -> void:
	if not seen(what):
		memory()["seen"] = memory().get("seen", []) + [what]


# --- the way in ---

func begin(of: Node) -> void:
	run = of
	name = "Finale"
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	run._layer.add_child(_back)
	run._layer.move_child(_back, run.screen_fx.get_index())
	run._layer.add_child(_view)
	# Over the hall and what is laid over it, under the words of the HUD.
	run._layer.move_child(_view, run._hud.get_index())
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	run._controls.ruin = func(what: String, corner: Vector2, on: CanvasItem) -> bool:
		if hud == "":
			return false
		run._hud._ruin(what, corner, on)
		return true
	var beyond := Node2D.new()
	beyond.draw.connect(_draw_beyond.bind(beyond))
	run._room.add_child(beyond)
	if run.lights:
		# Elsewhere there is only the dark past the walls.
		run.lights._outside.hide()
	_arena.centered = false
	_arena.position = Vector2(0, -64)
	run._room.add_child(_arena)
	_dress_hall(1)
	SpriteLibrary.warm(Guard.sheets_of(1) + Limb.sheets() + ["boss-final-shield", "fx-final-open", "fx-final-gift", "scene-arena-gvard-2"])
	memory()["tries"] = int(memory().get("tries", 0)) + 1
	run._hero.position = Vector2(240, 244)
	_place_guard()
	_enter_world(Corridor.new(), _opening, not seen("corridor"))
	see("corridor")
	SaveGame.save()


## What the hall floats in: seen once the camera draws back.
func _draw_beyond(on: Node2D) -> void:
	# Kept here: it is drawn once, and the sheets are let go of between the forms.
	var picture := SpriteLibrary.frame("bg-rift-far", 0)
	on.set_meta(&"picture", picture)
	for x in [-1, 0, 1]:
		on.draw_texture_rect(picture, Rect2(-240 + x * 960, -190, 960, 540), false, Color(0.8, 0.75, 0.9))


func _dress_hall(state: int) -> void:
	_arena.sprite_frames = SpriteLibrary.animations({"idle": "scene-arena-gvard-%d" % state})
	_arena.play(&"idle")


func _place_guard() -> void:
	guard = Guard.new()
	var row: Dictionary = Data.floors[str(run.FLOORS)]
	guard.setup_guard(row["boss_hp"] * HEALTH * run._toughness(), row["dmg"] * run.Difficulty.damage(run.difficulty))
	guard.tempo = 1.0 + 0.06 * mini(run.difficulty, 4)
	guard.position = Vector2(240, 128)
	guard.floor_hp = guard.max_hp * FORMS[0]
	run._boss = guard
	run._add_enemy(guard)
	guard.tell.connect(run.add_tell)
	guard.omen.connect(_lay)
	guard.trick.connect(_trick)
	guard.shed.connect(func(from: Node2D) -> void:
		run.loot.drop("it-orb-blue", from.position.lerp(run._hero.position, 0.6)))


func _enter_world(world: Node2D, after: Callable, fresh: bool) -> void:
	_world = world
	_world.run = run
	_world.fresh = fresh
	_world.damage = guard.damage * ELSEWHERE
	_after = after
	_back.add_child(_world)
	run._controls.release()
	run._controls.hub = true
	run._controls.set_action("JUMP" if not _world is FallWorld else "")
	_fit()
	_world.begin()


func _leave_world() -> void:
	_world.queue_free()
	_world = null
	run._controls.release()
	run._controls.hub = false
	run._controls.set_action("")
	var next := _after
	_after = Callable()
	next.call()


func _fit() -> void:
	if not _world:
		return
	var size := _view.size
	var large := size.y / 270.0
	_world.scale = Vector2(large, large)
	_world.spare = maxf((size.x / large - 480.0) / 2.0, 0.0)
	_world.position = Vector2((size.x - 480.0 * large) / 2.0, 0) + _world.jolt()


## The jump of the places seen from the side: any button on the right does it.
func jump() -> bool:
	if _world:
		_world.jump()
	return _world != null


# --- step ---

## True while the hall itself must stand still.
func step(delta: float) -> bool:
	_time += delta
	_flash = maxf(_flash - delta, 0.0)
	hud_time += delta
	_view.queue_redraw()
	run._controls.visible = not hides_hud
	run._bag.visible = not hides_hud and _world == null
	run._buffs.visible = run._bag.visible
	if hides_hud or _world:
		run.hints.line = ""
	run._controls.queue_redraw()
	if _frame_time >= 0:
		_frame_time += delta
	if _world:
		_world.stick = run._controls.move_vector()
		var on: bool = _world.step(delta)
		_fit()
		if not on:
			_leave_world()
		return true
	if not _beat.is_empty() or not _beats.is_empty():
		return _step_beats(delta)
	if _rewinding >= 0:
		_step_rewind(delta)
		return true
	_step_fight(delta)
	return false


func _play(beats: Array) -> void:
	_beats.append_array(beats)


func _step_beats(delta: float) -> bool:
	if _beat.is_empty():
		_beat = _beats.pop_front()
		_beat_left = _beat[0]
		_beat_time = 0.0
		if _beat[1].is_valid():
			_beat[1].call()
	var frozen: bool = _beat[2]
	_beat_left -= delta
	_beat_time += delta
	_scene_time += delta
	_cards_time += delta
	if not frozen:
		_step_blows(delta)
	if _beat_left <= 0:
		_beat = []
	return frozen


## [seconds, what to do at its beginning, whether the hall stands still meanwhile]
func _beat_of(seconds: float, enter := Callable(), frozen := false) -> Array:
	return [seconds, enter, frozen]


func say(face: String, words: Array, who := NAME) -> void:
	run._hud.say(words.map(func(line: String) -> Array: return [face, who, line]))


func _step_fight(delta: float) -> void:
	_step_blows(delta)
	_step_limbs()
	if not run._hero.is_alive():
		return
	_remember(delta)
	_step_echo(delta)
	_step_marks(delta)
	_step_squeeze(delta)
	if guard.staged:
		return
	if guard.phase == 2 and not _squeezed and guard.hp < guard.max_hp * SQUEEZE_AT:
		_squeezed = true
		_begin_squeeze()
	elif guard.phase == 3 and not _broken and guard.hp < guard.max_hp * BREAK_AT:
		_broken = true
		_begin_break()
	elif guard.phase == 4 and not _spliced and guard.hp < guard.max_hp * SPLICE_AT:
		_spliced = true
		_begin_splices()
	elif guard.spent() and _squeeze < 0:
		match guard.phase:
			1: _to_second()
			2: _to_third()
			3: _false_victory()
			4: _fall()


# --- blows ---

func _lay(shape: Dictionary) -> Node2D:
	var omen := Omen.new()
	for key: String in shape:
		omen.set(key, shape[key])
	omen.by = NAME
	run._world.add_child(omen)
	_omens.append(omen)
	if omen.sound != "":
		Sound.play(omen.sound)
	return omen


## Whether he himself is there, so that the camera must take him in.
func wide() -> bool:
	return guard != null and not guard.away and _squeeze < 0


## The floor his far blows and his limbs keep to.
func field() -> Rect2:
	return HOLES[_hole()].grow(-6) if _squeeze >= 0 else run._room.inner()


# --- his limbs ---

func _call_limbs(names: Array) -> void:
	for i in names.size():
		var limb := Limb.new()
		limb.setup_limb(names[i], guard, i)
		limb.lay = _lay
		limb.field = field
		limb.hush = func() -> bool: return not _curtains.is_empty() or _echo_time >= 0 or not _marks.is_empty()
		limb.broken.connect(_break_limb)
		limb.position = guard.position
		run._add_enemy(limb)
		_limbs.append(limb)


func _next_limbs() -> void:
	if guard.bodiless:
		_call_limbs(LIMBS_WITHIN)
		return
	var sets: Array = LIMBS[guard.phase - 1]
	_call_limbs(sets[_limb_sets % sets.size()])
	_limb_sets += 1


func _step_limbs() -> void:
	guard.field = field()
	for limb: Node2D in _limbs.duplicate():
		if not guard.away:
			limb.withdraw()
		if limb.state == "gone":
			_drop_limb(limb)
	# In his small place there are always more of them.
	if guard.away and guard.bodiless and _limbs.size() < 2 and _squeeze > 0 and _squeeze < SQUEEZE_TIME - 2.5 and not guard.staged:
		_call_limbs(["hand"])


func _drop_limb(limb: Node2D) -> void:
	_limbs.erase(limb)
	run._enemies.erase(limb)
	limb.queue_free()


func _break_limb(limb: Node2D) -> void:
	var at: Vector2 = limb.position + Vector2(0, -limb.chest)
	Sound.play("bonebreak")
	run.feel.stop(0.07)
	run.feel.shake(0.22, 3.5)
	run.effect("fx-blood-nova", at).scale = Vector2.ONE * 3.0
	run.effect("fx-part-burst-crystals" if limb.hangs() else "fx-part-burst-pixels", at).scale = Vector2.ONE * 1.6
	run.effect("fx-part-burst-feathers", at + Vector2(0, -14)).scale = Vector2.ONE * 1.3
	run.loot.drop("it-orb-blue", limb.position.lerp(run._hero.position, 0.4))
	var whole := _limbs.filter(func(other: Node2D) -> bool: return other != limb and not other.state in ["broken", "gone"])
	guard.shorten(whole.is_empty())
	if whole.is_empty() and not guard.bodiless:
		Sound.play("guardscream")
		run.feel.shake(0.5, 4.0)


## He lands, strikes with all his weight, or leaves.
func _weight(what: String) -> void:
	var at: Vector2 = guard.position
	match what:
		"coming":
			Sound.play("guardrise")
			run.feel.shake(1.0, 2.0)
		"here":
			Sound.play("guardslam")
			run.feel.stop(0.08)
			run.feel.shake(0.5, 6.0)
			for side: float in [-1.0, 0.0, 1.0]:
				run.effect("fx-combo-slam", at + Vector2(side * 74.0, 4 - absf(side) * 8)).scale = Vector2.ONE * 2.0
		"heavy":
			Sound.play("guardslam")
			run.feel.stop(0.09)
			run.feel.shake(0.35, 5.0)
		"tired":
			Sound.play("guardbreath")
			run.effect("fx-combo-slam", at + Vector2(-84 if guard._sprite.flip_h else 84, 0)).scale = Vector2.ONE * 2.0
		"leaving":
			Sound.play("guardsink")
			run.feel.shake(0.6, 2.0)


func _hang(kind: String) -> void:
	var curtain := Curtain.new()
	curtain.kind = kind
	curtain.damage = guard.damage
	curtain.by = NAME
	curtain.tempo = guard.tempo
	curtain.way = 1.0 if run._hero.position.x > 240 else -1.0
	curtain._lane = clampf(run._hero.position.x, 80.0, 400.0)
	run._world.add_child(curtain)
	_curtains.append(curtain)


## A long blow with a rule of its own. It lies with the curtains, and goes when they go.
func _rule(rule: Node2D) -> Node2D:
	rule.damage = guard.damage
	rule.by = NAME
	rule.tempo = guard.tempo
	rule.guard = guard
	rule.z_index = -1
	rule.jolt.connect(func() -> void: run.feel.shake(0.25, 4.0))
	rule.begin(run._hero)
	run._world.add_child(rule)
	_curtains.append(rule)
	return rule


func _downhill() -> void:
	guard._until(_rule(Slope.new()).length())


func _twelve() -> void:
	var dial := Dial.new()
	# The first time the hands only go forward: one thing to learn at a time.
	dial.backwards = seen("twelve")
	see("twelve")
	guard.settle(Dial.CENTRE)
	guard._until(_rule(dial).length() + 1.2)


func _toll() -> void:
	var toll := Toll.new()
	toll.form = guard.phase
	guard._until(_rule(toll).length() + 0.4)
	toll.z_index = 6
	if not seen("toll"):
		see("toll")
		say(_face(), ["You are so proud of what you took from me. Stand in it."])


## True while he has his own bar in his hands: the HUD has none to show.
func bar_taken() -> bool:
	return _curtains.any(func(curtain: Node2D) -> bool: return curtain is Toll)


func _step_blows(delta: float) -> void:
	for omen: Node2D in _omens.duplicate():
		if not omen.step(delta, run._hero):
			_omens.erase(omen)
			omen.queue_free()
		elif omen.struck and not omen.has_meta(&"felt"):
			omen.set_meta(&"felt", true)
			run.feel.shake(0.1, 2.0)
	for curtain: Node2D in _curtains.duplicate():
		if not curtain.step(delta, run._hero):
			_curtains.erase(curtain)
			curtain.queue_free()


## Nothing flies or lies any more.
func clear() -> void:
	for blow: Node2D in _omens + _curtains:
		blow.queue_free()
	_omens.clear()
	_curtains.clear()
	run._clear_tells()
	for shot: Node2D in run._enemy_shots:
		shot.queue_free()
	run._enemy_shots.clear()
	for limb: Node2D in _limbs.duplicate():
		_drop_limb(limb)
	_echo_time = -1.0
	_marks.clear()
	if is_instance_valid(_shade):
		_shade.queue_free()


func _trick(what: String) -> void:
	match what:
		"rewind": _begin_rewind()
		"recall": _begin_recall()
		"wave": _hang("wave")
		"downhill": _downhill()
		"twelve": _twelve()
		"toll": _toll()
		"limbs": _next_limbs()
		"coming", "here", "heavy", "tired", "leaving": _weight(what)
		"slam":
			run.feel.shake(0.4, 5.0)
			run.effect("fx-wall-slam", guard.position + Vector2(84 if guard.position.x > 240 else -84, -70)).scale = Vector2.ONE * 4.0
			Sound.play("explosion")
			if not seen("slam"):
				see("slam")
				say(_face(), ["...Too hard."])
		_: _hang(what.get_slice(":", 1))


# --- time runs back ---

func _remember(delta: float) -> void:
	var hero: Node2D = run._hero
	_trace.append([hero.position, hero.hp, guard.hp, hero.aim.x < 0])
	if _trace.size() > int(REWOUND * 60):
		_trace.pop_front()
	_walk_wait -= delta
	if _walk_wait <= 0 and hero.velocity.length() < 4 or _walk_wait < -1.2:
		_walk_wait = 1.0
		_walked.append(hero.position)
		if _walked.size() > SPOTS:
			_walked.pop_front()


func _begin_rewind() -> void:
	if _trace.size() < 60:
		return
	_rewinding = 0.0
	Sound.play("timestop")
	run._controls.release()
	if not seen("rewind"):
		see("rewind")
		say("por-boss-final-p2" if guard.phase == 2 else "por-boss-final-p4", ["Time obeys me. Go back. Do it again.", "I know every step you took."])


func _step_rewind(delta: float) -> void:
	_rewinding += delta
	var share := clampf(_rewinding / REWIND, 0.0, 1.0)
	var at: Array = _trace[int((1.0 - share) * (_trace.size() - 1))]
	run._hero.position = at[0]
	if share < 1.0:
		return
	_rewinding = -1.0
	# Everything flows back, for both of them.
	var first: Array = _trace[0]
	run._hero.hp = maxf(run._hero.hp, minf(first[1], run._hero.max_hp))
	guard.hp = clampf(first[2], guard.hp, guard.max_hp)
	for shot: Node2D in run._enemy_shots:
		shot.queue_free()
	run._enemy_shots.clear()
	_echo = _trace.duplicate()
	_echo_time = 0.0
	_echo_due = 0.25
	_trace.clear()
	if is_instance_valid(_shade):
		_shade.queue_free()
	_shade = AnimatedSprite2D.new()
	_shade.sprite_frames = SpriteLibrary.animations({"idle": "fx-echo-idle", "run": "fx-echo-run"})
	_shade.scale = Vector2.ONE * 4.0 / 3.0
	_shade.offset = Vector2(0, -21)
	_shade.position = _echo[0][0]
	run._world.add_child(_shade)
	_shade.draw.connect(_draw_path)


func _step_echo(delta: float) -> void:
	if _echo_time < 0:
		return
	_echo_time += delta
	var index := int(_echo_time * 60.0)
	if index >= _echo.size():
		_echo_time = -1.0
		run.effect("fx-part-burst-pixels", _shade.position + Vector2(0, -14))
		_shade.queue_free()
		return
	var to: Vector2 = _echo[index][0]
	_shade.flip_h = _echo[index][3]
	_shade.play(&"run" if to.distance_to(_shade.position) > 0.3 else &"idle")
	_shade.position = to
	_shade.queue_redraw()
	# The guard strikes at the shade: where it will be, that is where not to go again.
	_echo_due -= delta
	if _echo_due <= 0:
		_echo_due = 0.3
		var next: Vector2 = _echo[mini(index + 30, _echo.size() - 1)][0]
		_lay({"kind": "echo", "position": next, "damage": guard.damage * 0.8, "tempo": guard.tempo})
		if int(_echo_time * 10) % 2 == 0:
			Sound.play("bossattack")


## Dots along the way the shade is about to take.
func _draw_path() -> void:
	if _echo_time < 0:
		return
	var index := int(_echo_time * 60.0)
	var frame := int(_time * 10.0) % 8
	for n in range(5, 32, 5):
		if index + n < _echo.size():
			var at: Vector2 = (_echo[index + n][0] - _shade.position) / _shade.scale
			var dot := SpriteLibrary.frame("fx-echo-path", (frame + n) % 8)
			_shade.draw_texture(dot, at - dot.get_size() / 2.0)
	var last: Vector2 = (_echo[mini(index + 32, _echo.size() - 1)][0] - _shade.position) / _shade.scale
	var end := SpriteLibrary.frame("fx-echo-path-end", frame)
	_shade.draw_texture(end, last - end.get_size() / 2.0)


## The places the hero kept to last time, or earlier in this fight if there was no last time.
func _begin_recall() -> void:
	var spots: Array = memory().get("spots", []).map(func(at: Array) -> Vector2: return Vector2(at[0], at[1]))
	var old := spots.size() >= 4
	if not old:
		spots = _walked.duplicate()
	_marks.assign(spots.slice(-6))
	# And where the hero stands now: nobody gets off by standing still.
	_marks.append(run._hero.position)
	_marks_time = 0.0
	Sound.play("curse")
	if old and not seen("recall"):
		see("recall")
		say(_face(), ["You stood here. And here. I remember it all."])


func _step_marks(delta: float) -> void:
	if _marks.is_empty():
		return
	var before := _marks_time
	_marks_time += delta
	if before == 0.0:
		for at: Vector2 in _marks:
			var mark: AnimatedSprite2D = run.effect("fx-final-recall-mark", at + Vector2(0, -8))
			mark.z_index = -1
	if _marks_time > 0.75:
		for at: Vector2 in _marks:
			_lay({"kind": "pillar", "position": at, "damage": guard.damage * 0.9, "scale": Vector2.ONE * 1.7, "tempo": 1.0})
		Sound.play("magic")
		_marks.clear()


func _face() -> String:
	return ["por-boss-final", "por-boss-final-p2", "por-boss-final-p3", "por-boss-final-p4"][guard.phase - 1]


# --- scenes of the fight ---

## The first blow. Without the gift it is also the last one.
func _opening() -> void:
	run.screen_fx.wipe("fx-tr-iris", false, 0.4)
	var tries := int(memory().get("tries", 1))
	if not gifted():
		_play([_beat_of(1.5), _beat_of(0.72, func() -> void:
			guard.perform("boss-final-atk")
			guard._sprite.flip_h = run._hero.position.x < guard.position.x
			_overlay("fx-final-open", guard.position, guard._sprite.flip_h)
			Sound.play("bosswarn")), _beat_of(0.5, _burn), _beat_of(600.0)])
		return
	_play([_beat_of(0.7), _beat_of(0.6, func() -> void:
		guard.perform("boss-final-shield")
		guard._sprite.flip_h = run._hero.position.x < guard.position.x
		_dome()
		Sound.play("shield")), _beat_of(1.0, func() -> void:
		_burst_light(Color.WHITE, 0.35)
		run.feel.shake(0.5, 5.0)
		# His light also closes the wounds of the way here: this fight is met whole.
		run._hero.hp = run._hero.max_hp
		run._hero.energy = run._hero.max_energy
		run.screen_fx.flash("fx-flash-heal")
		Sound.play("explosion"))])
	if tries <= 2 or not seen("gift"):
		see("gift")
		_play([_beat_of(1.2, func() -> void: say("por-boss-final-surprise", ["You should be ash.", "...His light. So he still hides behind others."])),
			_beat_of(1.6, _begin_fight)])
	else:
		_play(_full_stops(tries))


## He greets whoever comes back word by word, and every full stop is a blow. The last line is cut off
## by the first true one: nobody is safe here because someone is talking.
func _full_stops(tries: int) -> Array:
	var words: Array = [["You.", "Came.", "Back."], ["Again.", "And.", "Again."], ["Try.", "Number.", "%d." % tries]][tries % 3]
	var rest := ["And I was going to let you finish read-", "And you did not even see my face the last ti-", "And you still do not know what comes aft-",
		"And this time you should mind the scr-", "And the last time I almost felt someth-"][clampi(int(memory().get("fell", 0)), 0, 4)] as String
	if int(memory().get("won", 0)) > 0:
		words = ["You.", "Ended.", "Me."]
		rest = "And the Heart did not let me stay end-"
	var beats := [_beat_of(0.25, func() -> void: guard.perform("boss-final-count"))]
	var said := ""
	for i in 3:
		said = (said + " " + words[i]).strip_edges()
		beats.append(_beat_of(0.95, _full_stop.bind(said, i)))
	beats.append(_beat_of(0.35))
	var pieces := rest.split(" ")
	for i in range(1, pieces.size() + 1):
		beats.append(_beat_of(0.15, func() -> void: say("por-boss-final", [" ".join(pieces.slice(0, i))])))
	beats.append(_beat_of(1.5, func() -> void:
		run._hud.hush()
		guard.perform("boss-final-atk")
		_lay({"kind": "cuts1", "position": Vector2(240, 144), "damage": guard.damage * ELSEWHERE, "sound": "sword", "flipped": run._hero.position.x > 240})))
	beats.append(_beat_of(0.2, func() -> void:
		_begin_fight()
		guard._rest = 1.5))
	return beats


## A row of pillars through the hero: down the hall, across it, and down again.
func _full_stop(said: String, i: int) -> void:
	say("por-boss-final", [said])
	Sound.play("block")
	var at: Vector2 = run._hero.position
	for n in range(-9, 10):
		var place := at + (Vector2(0, n * 34.0) if i % 2 == 0 else Vector2(n * 54.0, 0))
		if run._room.inner().has_point(place):
			_lay({"kind": "pillar", "position": place, "damage": guard.damage * ELSEWHERE, "scale": Vector2.ONE * 1.35})


func _burn() -> void:
	burning = true
	var hero: Node2D = run._hero
	_burst_light(Color(1.0, 0.85, 0.7), 0.6)
	run.feel.shake(0.8, 7.0)
	Sound.play("explosion")
	Sound.play("fireball")
	run.effect("fx-part-burst-feathers", hero.position + Vector2(0, -14))
	run._lay("dec-body-ash", hero.position)
	memory()["met"] = true
	SaveGame.save()
	hero.last_blow = NAME
	hero.aegis = false
	hero._shield_left = 0.0
	hero.hp = 0.0
	hero._fall_if_spent()


func _overlay(sprite: String, at: Vector2, mirror: bool) -> void:
	var over: AnimatedSprite2D = run.effect(sprite, at)
	over.offset.y = Guard.SOLES - SpriteLibrary.frame(sprite).get_height() / 2.0
	over.flip_h = mirror
	over.scale = Vector2.ONE * Guard.SIZE
	over.z_index = 2


func _dome() -> void:
	var dome: AnimatedSprite2D = run.effect("fx-final-gift", run._hero.position + Vector2(0, 8))
	dome.offset.y = -SpriteLibrary.frame("fx-final-gift").get_height() / 2.0
	dome.z_index = 2


func _burst_light(color: Color, seconds: float) -> void:
	# Hard white is spared for those who have turned the shaking off.
	_flash_color = color if Meta.setting("shake") else Color(color, 0.35)
	_flash = seconds


func _begin_fight() -> void:
	unveiled = true
	guard.staged = false
	guard.halt()
	run._hud.banner("ui-hud-warning")
	Sound.play("bossroar")
	SpriteLibrary.warm(Guard.sheets_of(2) + ["boss-final-cut12"])


## The hall stands, nothing hurts, and the guard changes. "turn" is how far into the change the hall
## itself is changed with him.
func _change(sprite: String, seconds: float, form: int, lines: Array, then := Callable()) -> void:
	guard.staged = true
	guard.halt()
	clear()
	run.feel.shake(0.4, 4.0)
	Sound.play("roar")
	run._hero.shield(seconds + 0.6)
	_play([_beat_of(seconds * 0.55, func() -> void: guard.perform(sprite)),
		_beat_of(seconds * 0.45, func() -> void:
			_burst_light(Color.WHITE, 0.25)
			_dress_hall(form)
			run.feel.shake(0.6, 5.0)
			Sound.play("explosion")),
		_beat_of(0.05, func() -> void:
			guard.dress(form)
			# The sheets of the form behind are let go of: each is a heavy one.
			SpriteLibrary.forget()
			guard.floor_hp = guard.max_hp * FORMS[form - 1] if form < 4 else 1.0
			if not lines.is_empty():
				say(_face(), lines)),
		_beat_of(0.7, then)])


func _to_second() -> void:
	_change("boss-final-cut12", 1.75, 2, ["You cracked it. I built this face to be loved."] if not seen("p2") else [], func() -> void:
		see("p2")
		_resume(["boss-final-cut23", "scene-arena-gvard-3"] + Guard.sheets_of(3)))


func _to_third() -> void:
	_change("boss-final-cut23", 3.4, 3, ["Look, then. This is what the Heart left of me."] if not seen("p3") else [], func() -> void:
		see("p3")
		_resume(["scene-dim-smash", "scene-dim-smash-hero-" + run._hero.id]))


func _resume(warm: Array) -> void:
	guard.staged = false
	guard.halt()
	_trace.clear()
	SpriteLibrary.warm(warm)


# --- his own small place ---

func _begin_squeeze() -> void:
	guard.staged = true
	guard.halt()
	clear()
	run._hero.shield(2.6)
	SpriteLibrary.warm(["fx-dim-frame", "bg-dim", "fx-mode-switch"])
	_play([_beat_of(0.9, func() -> void:
		guard.act("blink")
		run.effect("room-dim-portal-in", run._hero.position + Vector2(0, -30))
		Sound.play("teleport")
		if not seen("squeeze"):
			see("squeeze")
			say(_face(), ["Too much room for you here."])),
		_beat_of(0.35, func() -> void: _wipe("fx-mode-switch")),
		_beat_of(0.35, func() -> void:
			_arena.hide()
			_floor_of_bones(true)
			run._hero.position = Vector2(240, 205)
			guard.position = Vector2(240, 128)
			_squeeze = 0.0
			_resume([])
			# Here he has no body: the place is he.
			guard.go(true))])


var _bones: Node2D

func _floor_of_bones(on: bool) -> void:
	if is_instance_valid(_bones):
		_bones.queue_free()
		_bones = null
	if not on:
		return
	_bones = Node2D.new()
	_bones.draw.connect(func() -> void:
		_bones.draw_texture_rect(SpriteLibrary.frame("bg-dim"), Rect2(-80, -64, 640, 416), false)
		for x in range(3, 27):
			for y in range(3, 16):
				var tile := "room-dim-floor-%d" % ([0, 0, 1, 0, 2, 0, 0, 3][(x * 7 + y * 13) % 8])
				_bones.draw_texture(SpriteLibrary.frame(tile), Vector2(x, y) * 16.0)
		var frame := SpriteLibrary.frame("fx-dim-frame", _hole())
		_bones.draw_texture(frame, Vector2.ZERO))
	run._room.add_child(_bones)


func _hole() -> int:
	return clampi(int(_squeeze / SQUEEZE_TIME * 8.0), 0, 7)


func _step_squeeze(delta: float) -> void:
	if _squeeze < 0:
		return
	_squeeze += delta
	if is_instance_valid(_bones):
		_bones.queue_redraw()
	# The bones push inwards, and prick.
	var inside := HOLES[_hole()].grow(-9)
	var hero: Node2D = run._hero
	if not inside.has_point(hero.position):
		hero.position = hero.position.clamp(inside.position, inside.end)
		hero.hurt(guard.damage * 0.35, NAME)
	if (_squeeze < SQUEEZE_TIME and not guard.spent()) or guard.staged:
		return
	guard.staged = true
	guard.halt()
	clear()
	hero.shield(1.8)
	_play([_beat_of(0.35, func() -> void: _wipe("fx-mode-switch")),
		_beat_of(0.5, func() -> void:
			_squeeze = -1.0
			_floor_of_bones(false)
			_arena.show()
			guard.pinned = Vector2.INF
			run.effect("room-dim-portal-out", hero.position + Vector2(0, -30))),
		_beat_of(0.1, func() -> void:
			_resume([])
			guard._bag = ["toll"])])


# --- he breaks the screen ---

func _begin_break() -> void:
	guard.staged = true
	guard.halt()
	clear()
	run._hero.shield(4.0)
	_play([_beat_of(0.65, func() -> void:
		guard.act("cut")
		if not seen("break"):
			say(_face(), ["You look at those little bars more than at me."])),
		_beat_of(1.1, func() -> void:
			hud = "broken"
			hud_time = 0.0
			_burst_light(Color(1.0, 0.7, 0.95), 0.25)
			run.feel.shake(0.6, 6.0)
			Sound.play("sword")
			Sound.play("explosion")),
		_beat_of(1.25, func() -> void:
			_show_scene("scene-dim-smash", true)
			Sound.play("explosion"), true),
		_beat_of(0.0, func() -> void:
			_end_scene()
			_frame_kind = "side"
			_frame_time = 0.0
			SpriteLibrary.warm(["scene-dim-drop", "scene-dim-drop-hero-" + run._hero.id, "fall-eye-idle", "bg-fall-space"])
			_enter_world(SideWorld.new(), _to_fall, not seen("break")), true)])


func _to_fall() -> void:
	_play([_beat_of(1.0, func() -> void:
		_show_scene("scene-dim-drop", true)
		Sound.play("rockfall"), true),
		_beat_of(0.0, func() -> void:
			_end_scene()
			_frame_kind = "fall"
			_frame_time = 0.0
			SpriteLibrary.warm(["scene-dim-return", "scene-dim-return-hero-" + run._hero.id])
			_enter_world(FallWorld.new(), _to_hall, not seen("break")), true)])


func _to_hall() -> void:
	see("break")
	_play([_beat_of(1.0, func() -> void:
		_frame_time = -1.0
		_show_scene("scene-dim-return", true)
		Sound.play("holy"), true),
		_beat_of(1.0, func() -> void:
			_end_scene()
			run._hero.position = Vector2(240, 230)
			run._hero.shield(2.2)
			guard.position = Vector2(240, 128)
			hud = "restored"
			hud_time = 0.0
			run.feel.shake(0.4, 5.0)
			Sound.play("levelup")),
		_beat_of(0.1, func() -> void:
			hud = ""
			_resume(["boss-final-cut34", "scene-arena-gvard-4"] + Guard.sheets_of(4)))])


# --- the victory that is none ---

func _false_victory() -> void:
	guard.staged = true
	guard.halt()
	clear()
	run._hero.shield(30.0)
	var known := seen("fake")
	see("fake")
	SpriteLibrary.warm(["fx-final-fakewin-hand", "fx-final-fakewin-peek", "ui-reward-common", "ui-reward-rare", "ui-reward-epic"]
		+ range(1, 8).map(func(i: int) -> String: return POWER[i - 1]))
	_play([_beat_of(1.5, func() -> void:
		guard.perform("boss-final-break")
		run.feel.stop(0.25)
		_burst_light(Color.WHITE, 0.5)
		Sound.play("bossfree")),
		_beat_of(1.4, func() -> void:
			guard.modulate.a = 0.0
			run._hud.banner("ui-hud-clear")
			Sound.play("levelup")),
		_beat_of(9.0 if not known else 1.6, func() -> void:
			hides_hud = true
			_cards = ["ui-reward-common", "ui-reward-rare", "ui-reward-epic"]
			_picked = 1 if known else -1
			_cards_time = 0.0
			_dark = 0.6
			run._controls.release(), true),
		_beat_of(0.75, func() -> void:
			if _picked < 0:
				_picked = 1
			_cards_time = 100.0
			_burst_light(Color(1.0, 0.6, 0.9), 0.2)
			Sound.play("explosion")
			Sound.play("roar"), true),
		_beat_of(1.0, func() -> void: _cards_time = 200.0, true),
		_beat_of(0.0, func() -> void:
			_cards.clear()
			_dark = 0.0
			hides_hud = false
			guard.modulate.a = 1.0
			_change("boss-final-cut34", 2.3, 4, ["No one wins here. I only let you look at it."] if not known else ["Did you reach for it again?"], _power))])


const POWER: Array[String] = ["scene-final-power-1-windup", "scene-final-power-2-strike", "scene-final-power-3-dome", "scene-final-power-4-pause",
	"scene-final-power-5-windup2", "scene-final-power-6-strike2", "scene-final-power-7-after"]


## Two blows no one should live through: the gift holds the first, and breaks under the second.
func _power() -> void:
	guard.staged = true
	if seen("power"):
		_after_power()
		return
	see("power")
	var beats := []
	for i in POWER.size():
		var data := SpriteLibrary.entry(POWER[i])
		var long: float = float(data["frames"]) / float(data["fps"]) + [0.0, 0.0, 0.9, 0.5, 0.2, 0.25, 0.9][i]
		beats.append(_beat_of(long, _strike_of_power.bind(i), true))
	_play(beats + [_beat_of(0.0, _after_power, true)])


func _strike_of_power(i: int) -> void:
	_show_scene(POWER[i], false, i in [2, 6])
	match i:
		0, 4:
			Sound.play("curse")
		1, 5:
			Sound.play("bosswarn")
			get_tree().create_timer(0.62 if i == 1 else 0.2, false).timeout.connect(func() -> void:
				Sound.play("explosion")
				Sound.play("bossattack"))
		2:
			Sound.play("shield")
			say("por-myst-seraph", ["Hold on. I am holding it."], SERAPH)
		6:
			say("por-myst-seraph", ["That was all I had. The rest is yours."], SERAPH)


func _after_power() -> void:
	_end_scene()
	guard.position = Vector2(240, 128)
	# The long shield of the scenes ends here: only a moment to look round is left of it.
	run._hero._shield_left = 1.6
	var holes: Array[Vector2i] = []
	for cell: Array in Omen.masks()["holes"]:
		holes.append(Vector2i(int(cell[0]), int(cell[1])))
	run._room.open_pits(holes)
	run._hero.position = run._room.free_near(Vector2(240, 214))
	_resume(["boss-final-death", "scene-end-crystal"])


# --- he cuts the fight to pieces ---

## Pieces of blows the hero already knows, one hard cut after another, and then he is out of breath.
func _begin_splices() -> void:
	_splicing = true
	guard.halt()
	guard.held = true
	clear()
	SpriteLibrary.warm(["boss-final-ridle", "boss-final-idle", "boss-final-atk", "fx-rewind-clock"])
	run._hero.shield(1.2)
	_play([_beat_of(1.1, func() -> void:
		guard.act("cut")
		say(_face(), ["You have seen all of it. Then see all of it."])),
		_beat_of(0.0, func() -> void: run._hud.hush())]
		+ _splice(Vector2(240, 190), Vector2(122, 160), "boss-final-ridle", 1.95, func() -> void:
			var slope := Slope.new()
			slope.ways = [Vector2.UP] as Array[Vector2]
			slope.both = false
			_rule(slope))
		+ _splice(Vector2(310, 190), Dial.CENTRE, "boss-final-idle", 2.05, func() -> void:
			var dial := Dial.new()
			dial.only_last = 1.6
			dial.turned = (run._hero.position - Dial.CENTRE).angle() + Dial.HOUR * (1.3 if randf() < 0.5 else -1.3)
			_rule(dial))
		+ _splice(Vector2(170, 190), Vector2(240, 128), "", 2.1, func() -> void:
			var toll := Toll.new()
			toll.form = 4
			toll.thrown = 1
			_rule(toll).z_index = 6)
		+ _splice(Vector2(240, 214), Vector2(240, 128), "boss-final-atk", 1.75, func() -> void:
			_lay({"kind": "cuts1", "position": Vector2(240, 144), "damage": guard.damage * 0.8, "sound": "sword"}))
		+ [_beat_of(0.6, _black, true),
		_beat_of(3.2, func() -> void:
			_dark = 0.0
			_put_at(Vector2(240, 200), Vector2(240, 128))
			guard.tire()
			guard.open(3.2)
			say("por-boss-final-tired", ["...Enough. Stand still."])),
		_beat_of(0.1, _end_splices)])


func _black() -> void:
	clear()
	# Dim, not dark, for those who have turned the shaking off.
	_dark = 1.0 if Meta.setting("shake") else 0.6
	Sound.play("snap")


func _put_at(hero_at: Vector2, guard_at: Vector2) -> void:
	var hero: Node2D = run._hero
	hero.break_dash()
	hero.position = run._room.free_near(hero_at)
	hero.leap(Vector2.ZERO, 0.5)
	guard.position = guard_at
	run.effect("fx-teleport", hero.position + Vector2(0, -14))


## A cut, and a piece of the fight on the other side of it.
func _splice(hero_at: Vector2, guard_at: Vector2, look: String, seconds: float, blow: Callable) -> Array:
	return [_beat_of(0.13, _black, true), _beat_of(seconds, func() -> void:
		_dark = 0.0
		_put_at(hero_at, guard_at)
		if look != "":
			guard.perform(look, look.ends_with("idle"))
		else:
			guard.act("cut")
		blow.call())]


func _end_splices() -> void:
	_splicing = false
	_dark = 0.0
	guard.held = false
	guard.halt()
	_trace.clear()


# --- the end ---

func _fall() -> void:
	guard.staged = true
	guard.halt()
	clear()
	run._hero.shield(60.0)
	run._controls.release()
	unveiled = false
	memory()["won"] = int(memory().get("won", 0)) + 1
	memory().erase("spots")
	run.feel.stop(0.3)
	Sound.play("bossfree")
	_play([_beat_of(1.0, func() -> void: _burst_light(Color.WHITE, 0.4)),
		_beat_of(4.6, func() -> void: say("por-boss-final-tired", ["Stop. It is... quiet."])),
		_beat_of(5.6, func() -> void: say("por-boss-final-memory", ["There were two of us at the gate. I only wanted to hold it once."])),
		_beat_of(2.7, func() -> void:
			guard.perform("boss-final-death")
			Sound.play("bosslight")),
		_beat_of(0.6, func() -> void:
			guard.hide()
			_burst_light(Color.WHITE, 0.9)),
		_beat_of(10.5, func() -> void:
			_show_scene("scene-end-crystal", false, true)
			say("por-myst-seraph", ["It is over. And now the Heart is looking at you.", "He began the same way: he only picked it up."], SERAPH), true),
		_beat_of(0.4, func() -> void: run.finish_heart(), true)])


## The hero has fallen in this hall. He remembers where they stood.
func died() -> void:
	if burning:
		return
	memory()["fell"] = guard.phase
	if _splicing:
		_beats.clear()
		_beat = []
		clear()
		_end_splices()
	if not _walked.is_empty():
		memory()["spots"] = _walked.map(func(at: Vector2) -> Array: return [int(at.x), int(at.y)])
	SaveGame.save()
	if not _world and not guard.staged:
		guard.perform([["boss-final-clap", "boss-final-bow", "boss-final-again"][randi() % 3], ["boss-final-rclap", "boss-final-rbow", "boss-final-ragain"][randi() % 3],
			"boss-final-p3gloat", "boss-final-p4gloat"][guard.phase - 1])


## Back on their feet: a breath before it goes on.
func revived() -> void:
	clear()
	_trace.clear()
	guard.halt()
	run._hero.shield(2.0)


# --- pictures over everything ---

func _show_scene(sprite: String, with_hero: bool, loop := false) -> void:
	_scene = [sprite, sprite + "-hero-" + run._hero.id if with_hero else ""]
	_scene_time = 0.0
	_scene_loop = loop
	hides_hud = true


func _end_scene() -> void:
	_scene = []
	hides_hud = false


func _wipe(sprite: String) -> void:
	run.screen_fx.wipe(sprite, true, 0.33)
	get_tree().create_timer(0.36, false).timeout.connect(func() -> void: run.screen_fx.wipe(sprite, false, 0.33))
	Sound.play("snap")


## A tap: turns down a scene already known, or takes a card.
func tap(at: Vector2) -> bool:
	if not _cards.is_empty() and _picked < 0 and _cards_time > 0.6 and _cards_time < 90:
		for i in 3:
			if Rect2(_card_at(i) - Vector2(48, 44), Vector2(96, 88)).has_point(at):
				_picked = i
				_cards_time = 0.0
				Sound.play("click")
				# The mask looks out from behind it for a moment first.
				_beat_left = 1.9
				return true
	return false


func _card_at(i: int) -> Vector2:
	return Vector2(_view.size.x / 2.0 + (i - 1) * 112.0, _view.size.y / 2.0 + 14.0)


func _cover(sprite: String, frame: int, tint := Color.WHITE) -> void:
	var picture := SpriteLibrary.frame(sprite, frame)
	var size := _view.size
	var large := size.y / 270.0
	# Wider screens see the same picture, dim, behind the whole one.
	if size.x > 482.0 * large:
		var wide := size.x / 480.0
		_view.draw_texture_rect(picture, Rect2(0, (size.y - 270.0 * wide) / 2.0, size.x, 270.0 * wide), false, tint * Color(0.35, 0.35, 0.4))
	_view.draw_texture_rect(picture, Rect2((size.x - 480.0 * large) / 2.0, 0, 480.0 * large, size.y), false, tint)


func _strip(sprite: String, age: float, loop: bool) -> int:
	var data := SpriteLibrary.entry(sprite)
	var frame := int(age * float(data["fps"]))
	return frame % int(data["frames"]) if loop else mini(frame, int(data["frames"]) - 1)


func _stretch(sprite: String, frame: int, tint := Color.WHITE) -> void:
	_view.draw_texture_rect(SpriteLibrary.frame(sprite, frame), Rect2(Vector2.ZERO, _view.size), false, tint)


func _draw_view() -> void:
	var size := _view.size
	if _rewinding >= 0:
		_view.draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.3, 0.45, 0.35))
		_stretch("fx-rewind-lines", _strip("fx-rewind-lines", _rewinding, true))
		_stretch("fx-rewind-frame", _strip("fx-rewind-frame", _rewinding, true))
		var clock := SpriteLibrary.frame("fx-rewind-clock", _strip("fx-rewind-clock", _rewinding * 1.4, true))
		_view.draw_texture(clock, size / 2.0 - clock.get_size() / 2.0)
	if _world and _frame_time >= 0:
		var into := _frame_time < 0.5
		_stretch("ui-mode-frame-in" if into else "ui-mode-frame-loop", _strip("ui-mode-frame-in", _frame_time, false) if into else _strip("ui-mode-frame-loop", _frame_time, true))
		var gem := "ui-mode-gem-%s-%s" % [_frame_kind, "in" if into else "loop"]
		if _frame_time < 3.0:
			var at: Vector2 = _world.position + (_world.hero_at + Vector2(0, -62)) * _world.scale
			var picture := SpriteLibrary.frame(gem, _strip(gem, _frame_time, not into))
			_view.draw_texture(picture, at - picture.get_size() / 2.0)
			var words := "JUMP" if _frame_kind == "side" else "FALL"
			var wide := FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_view.draw_string_outline(FONT, at + Vector2(-wide / 2, -20), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color("0b0816"))
			_view.draw_string(FONT, at + Vector2(-wide / 2, -20), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("5cf07f"))
	if not _scene.is_empty():
		_view.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		_cover(_scene[0], _strip(_scene[0], _scene_time, _scene_loop))
		if _scene[1] != "":
			var large := size.y / 270.0
			_view.draw_texture_rect(SpriteLibrary.frame(_scene[1], _strip(_scene[1], _scene_time, false)), Rect2((size.x - 480.0 * large) / 2.0, 0, 480.0 * large, size.y), false)
	if _dark > 0:
		_view.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.09, _dark))
	if not _cards.is_empty():
		_draw_cards()
	if _flash > 0:
		_view.draw_rect(Rect2(Vector2.ZERO, size), Color(_flash_color, _flash_color.a * minf(_flash * 4.0, 1.0)))


func _draw_cards() -> void:
	var torn := _cards_time >= 200.0
	var pierced := _cards_time >= 100.0 and not torn
	if _cards_time < 90:
		var words := "CHOOSE YOUR REWARD"
		var wide := FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var at := Vector2((_view.size.x - wide) / 2, _view.size.y / 2 - 62)
		_view.draw_string_outline(FONT, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color("0b0816"))
		_view.draw_string(FONT, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ffe45e"))
	for i in 3:
		var middle := _card_at(i)
		var mine := i == _picked
		if mine and _cards_time < 90:
			# He looks out over the edge of the card.
			var peek := SpriteLibrary.frame("fx-final-fakewin-peek", _strip("fx-final-fakewin-peek", _cards_time * 1.05, false))
			_view.draw_texture(peek, middle - peek.get_size() / 2.0 + Vector2(0, -12))
		var sprite: String = _cards[i]
		var frame := 0
		if torn:
			sprite += "-tear"
			frame = _strip(sprite, _cards_time - 200.0, false)
		elif pierced and mine:
			frame = 3
		var picture := SpriteLibrary.frame(sprite, frame)
		var slide := (1.0 - minf(_cards_time * 4.0, 1.0)) * 60.0 if _picked < 0 else 0.0
		_view.draw_texture(picture, middle - picture.get_size() / 2.0 + Vector2(0, 12.0 + slide))
		if mine and _cards_time < 90:
			var fingers := SpriteLibrary.frame("fx-final-fakewin-peek-hands", _strip("fx-final-fakewin-peek-hands", _cards_time * 1.05, false))
			_view.draw_texture(fingers, middle - fingers.get_size() / 2.0 + Vector2(0, -12))
		if mine and pierced:
			var hand := SpriteLibrary.frame("fx-final-fakewin-hand", _strip("fx-final-fakewin-hand", _cards_time - 100.0, false))
			_view.draw_texture_rect(hand, Rect2(middle - hand.get_size() * 0.75 + Vector2(0, -20), hand.get_size() * 1.5), false)
