extends Node
## The end of a run: the way to the guard, the hall of the Heart and all that the guard does to the
## game itself. The run steps it first; while it returns true the hall stands still.

const Guard := preload("res://game/guard.gd")
const Skins := preload("res://game/skins.gd")
const Omen := preload("res://game/omen.gd")
const Curtain := preload("res://game/curtain.gd")
const Slope := preload("res://game/slope.gd")
const Dial := preload("res://game/dial.gd")
const Toll := preload("res://game/toll.gd")
const Limb := preload("res://game/limb.gd")
const Corridor := preload("res://game/corridor.gd")
const SideWorld := preload("res://game/side_world.gd")
const FallWorld := preload("res://game/fall_world.gd")
const Passage := preload("res://game/passage.gd")
const Meta := preload("res://game/meta.gd")
const Words := preload("res://game/guard_words.gd")
const ASH := preload("res://shaders/ash.gdshader")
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
## The way from one place to the next, drawn over both; null when there is none.
var _passage: Passage
## The view drawing in round the two of them at the very end.
var _closer: Tween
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
## What is due in the scene on show, by its own time: [moment, what].
var _due: Array = []
var _quake := 0.0
var _frame_time := -1.0
var _frame_kind := ""
var _flash := 0.0
var _flash_color := Color.WHITE
var _dark := 0.0
## How fast the dark goes, a second.
var _dawn := 0.0
var _rewinding := -1.0
var _shade: AnimatedSprite2D
var _time := 0.0
## Where the view rests while a scene wants it; INF leaves it to the fight.
var focus := Vector2.INF
## Only the words are left of the HUD, and only the stick of the controls.
var quiet := false
## His bar filling up again, 0 to 1; below 0 it only shows his health.
var _refill := -1.0
## Nothing reaches him: what flies at him goes out, and whoever walks at him is put back.
var _aloof := false
var _put_back := 0.0
## What has been said in this fight already.
var _told: Array[String] = []
## A line without a face or a box: [words, how long it has been up].
var _bark: Array = []
var _bark_wait := 9.0
var _health := 0.0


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
	SpriteLibrary.warm(Guard.sheets_of(1) + Limb.sheets() + [POWER[0], POWER[1], POWER[2], "scene-arena-gvard-2"])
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


## The run goes on without him: everything he has laid on it is taken off again.
func leave() -> void:
	clear()
	_beats.clear()
	_beat = []
	if _closer:
		_closer.kill()
	_back.queue_free()
	_view.queue_free()
	if run.lights:
		run.lights._outside.show()
	run._hud.say([])
	run._controls.ruin = Callable()
	run._controls.release()
	run._controls.hub = false
	run._controls.set_action("")
	for part: CanvasItem in [run._controls, run._bag, run._buffs, run._hero]:
		part.show()
	Sound.muffle(false)
	set_process(false)
	queue_free()


func _dress_hall(state: int) -> void:
	_arena.sprite_frames = SpriteLibrary.animations({"idle": "scene-arena-gvard-%d" % state})
	_arena.play(&"idle")


func _place_guard() -> void:
	guard = Guard.new()
	var row: Dictionary = Data.floors[str(run.FLOORS)]
	guard.setup_guard(row["boss_hp"] * HEALTH * run._toughness(), row["dmg"] * run.Difficulty.damage(run.difficulty))
	guard.tempo = 1.0 + 0.06 * mini(run.difficulty, 4)
	guard.position = Vector2(240, 128)
	run._boss = guard
	run._add_enemy(guard)
	# Only now is his health final: the trainer may have scaled it.
	guard.floor_hp = guard.max_hp * FORMS[0]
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


## A beat of the scene that covers the screen; what follows it changes the place beneath, and the
## passage opens over that by itself. "now": it begins at once, before the next picture is drawn, for
## a place that is already being left.
func _pass(kind: String, hub := Vector2(0.5, 0.5), now := false) -> Array:
	if now:
		_open_passage(kind, hub)
	return _beat_of(Passage.covered(kind), Callable() if now else _open_passage.bind(kind, hub), true)


func _open_passage(kind: String, hub: Vector2) -> void:
	if _passage:
		_passage.free()
	_passage = Passage.new()
	_view.add_child(_passage)
	_passage.size = _view.size
	_passage.hero_id = run._hero.id
	_passage.begin(kind, hub)
	hides_hud = true


func _step_passage(delta: float) -> void:
	if not _passage:
		return
	_passage.size = _view.size
	_passage.hero_at = run._hero.get_global_transform_with_canvas().origin
	if not _passage.step(delta):
		_passage.free()
		_passage = null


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
	_quake = maxf(_quake - delta, 0.0)
	_dark = clampf(_dark - _dawn * delta, 0.0, 1.0)
	if _dark == 0.0:
		_dawn = 0.0
	_step_words(delta)
	_step_man(delta)
	_step_refill(delta)
	if _aloof:
		_keep_off(delta)
	_view.queue_redraw()
	run._controls.visible = not hides_hud
	run._bag.visible = not hides_hud and not quiet and _world == null
	run._buffs.visible = run._bag.visible
	# Whoever has come this far needs no lessons.
	run.hints.line = ""
	run._controls.queue_redraw()
	if _frame_time >= 0:
		_frame_time += delta
	_step_passage(delta)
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
	_step_thoughts()
	_beat_left -= delta
	_beat_time += delta
	_scene_time += delta
	for row: Array in _due.duplicate():
		if _scene_time >= row[0]:
			_due.erase(row)
			row[1].call()
	if not frozen:
		_step_blows(delta)
	if _beat_left <= 0:
		_beat = []
	return frozen


## [seconds, what to do at its beginning, whether the hall stands still meanwhile]
func _beat_of(seconds: float, enter := Callable(), frozen := false) -> Array:
	return [seconds, enter, frozen]


func say(face: String, words: Array, who := NAME) -> void:
	# What is left of him at the end speaks whole words again.
	if who == NAME and guard and not is_instance_valid(_man):
		words = words.map(func(line: String) -> String: return Words.slur(line, guard.phase))
	_bark.clear()
	run._hud.say(words.map(func(line: String) -> Array: return [face, who, line]))


## One of the things he says at such a moment. The first time ever it is said to the face; later it
## is often only muttered, and not each time.
func _speak(moment: String, face := "") -> void:
	var fresh := not seen(moment)
	see(moment)
	if moment in _told and randf() > 0.3 or run._hud.talking() and not fresh:
		return
	_told.append(moment)
	var words: Array = _pick(Words.WORDS[moment], moment)
	if fresh or words.size() > 1 or face != "":
		say(_face() if face == "" else face, words)
	else:
		_mutter(words[0])


func _pick(from: Array, key: String) -> Variant:
	if not memory().has("said"):
		memory()["said"] = {}
	return Words.pick(from, key, memory()["said"])


func _seraph(moment: String) -> void:
	say("por-myst-seraph", _pick(Words.SERAPH[moment], "seraph " + moment), SERAPH)


## While nobody fights the words lie at the foot of the screen, clear of his face.
func words_low() -> bool:
	return quiet or _aloof or hides_hud or _world != null or guard.staged and _omens.is_empty()


# --- what he mutters ---

func _mutter(line: String) -> void:
	_bark = [Words.slur(line, guard.phase), 0.0]
	_bark_wait = randf_range(11.0, 18.0)
	Sound.play("guardwhisper")


func _bark_of(kind: String) -> void:
	_mutter(_pick(Words.BARKS[kind], kind))


## How long a muttered line stays.
static func bark_long(line: String) -> float:
	return 1.5 + line.length() / 15.0


## Silence is not left alone for long, and a hero who bleeds is noticed.
func _step_words(delta: float) -> void:
	if not _bark.is_empty():
		_bark[1] += delta
		if _bark[1] > bark_long(_bark[0]) or run._hud.talking():
			_bark.clear()
	var hero: Node2D = run._hero
	var lost: float = _health - hero.hp
	_health = hero.hp
	_bark_wait -= delta
	if not _bark.is_empty() or run._hud.talking() or not hero.is_alive() or hides_hud:
		return
	if _world:
		if _bark_wait <= 0:
			_bark_of("corridor" if _world is Corridor else "fall" if _world is FallWorld else "side")
			_bark_wait = 6.0
	elif guard.staged or not unveiled:
		return
	elif lost > 0 and _bark_wait < 7.0 and randf() < 0.35:
		_bark_of("low" if hero.hp < hero.max_hp * 0.3 else "hurt")
	elif _bark_wait <= 0:
		_bark_of("form %d" % guard.phase)


## Under his bar, each letter on its own feet.
func _draw_bark() -> void:
	var line: String = _bark[0]
	var age: float = _bark[1]
	var fade := clampf((bark_long(line) - age) * 2.5, 0.0, 1.0)
	var at := Vector2((_view.size.x - FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x) / 2.0, 30.0 if _world else 50.0)
	var restless: float = 0.5 + 0.4 * guard.phase
	for i in mini(int(age * 26.0), line.length()):
		var letter := line[i]
		var off: Vector2 = Vector2(sin(_time * 7.0 + i * 2.3), cos(_time * 9.0 + i * 1.7)) * restless * 0.5
		_view.draw_string_outline(FONT, at + off, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0.04, 0.03, 0.09, fade))
		_view.draw_string(FONT, at + off, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.72, 0.86, fade))
		at.x += FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x


# --- his bar ---

## How full his bar is on the screen. Three forms empty it to the last drop: it lies as he does. In
## the fourth it is full once more, and that time it is true.
func bar_share() -> float:
	if _refill >= 0:
		return ceilf(_refill * 7.0) / 7.0
	if guard.phase >= 3 and guard.spent():
		return 0.0
	var share: float = guard.hp / guard.max_hp
	if guard.phase < 4:
		return clampf(inverse_lerp(FORMS[2], 1.0, share), 0.0, 1.0)
	return clampf(share / FORMS[2], 0.0, 1.0)


## It fills by jerks, a heartbeat each.
func _step_refill(delta: float) -> void:
	if _refill < 0:
		return
	var before := ceilf(_refill * 7.0)
	_refill += delta / 2.1
	if ceilf(_refill * 7.0) > before:
		Sound.play("heartbeat")
	if _refill >= 1.0:
		_refill = -1.0 if guard.phase == 4 else 0.999


# --- nothing reaches him ---

func _keep_off(delta: float) -> void:
	var hero: Node2D = run._hero
	var chest := guard.position + Vector2(0, -80)
	for shot: Node2D in run._shots.duplicate():
		if shot.position.distance_to(chest) < 96 or shot.position.distance_to(guard.position) < 58:
			run._shots.erase(shot)
			run.effect("fx-part-burst-shield", shot.position).scale = Vector2.ONE * 0.6
			Sound.play("block")
			shot.queue_free()
			_refuse()
	_put_back -= delta
	if _put_back <= 0 and hero.is_alive() and hero.position.distance_to(guard.position) < 92:
		_put_back = 0.5
		hero.break_dash()
		hero.glide(guard.position.direction_to(hero.position) * 56.0, 0.22)
		run.effect("fx-part-burst-shield", hero.position.lerp(guard.position, 0.35) + Vector2(0, -16))
		Sound.play("block")
		_refuse()


func _refuse() -> void:
	if _bark.is_empty() and not run._hud.talking():
		_mutter((_pick(Words.WORDS["untouched"], "untouched") as Array)[0])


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
		"bare":
			Sound.play("heartbeat")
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
	_speak("downhill")


func _twelve() -> void:
	var dial := Dial.new()
	# The first time the hands only go forward: one thing to learn at a time.
	dial.backwards = seen("twelve")
	_speak("twelve")
	guard.settle(Dial.CENTRE)
	guard._until(_rule(dial).length() + 1.2)


func _toll() -> void:
	var toll := Toll.new()
	toll.form = guard.phase
	toll.bar = bar_share
	guard._until(_rule(toll).length() + 0.4)
	toll.z_index = 6
	_speak("toll")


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
		"coming", "here", "heavy", "bare", "leaving": _weight(what)
		"slam":
			run.feel.shake(0.4, 5.0)
			run.effect("fx-wall-slam", guard.position + Vector2(84 if guard.position.x > 240 else -84, -70)).scale = Vector2.ONE * 4.0
			Sound.play("explosion")
			_speak("slam")
		_:
			_hang(what.get_slice(":", 1))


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
	_speak("rewind")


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
	if old:
		_speak("recall")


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

## The blow. No one is meant to live through it: without the gift it is all there is of him, with it
## the light holds once and is spent.
func _opening() -> void:
	run.screen_fx.wipe("fx-tr-iris", false, 0.4)
	_aloof = true
	_health = run._hero.hp
	if not gifted():
		var again := seen("burnt")
		_play([_beat_of(0.9), _beat_of(2.6 if again else 3.8, func() -> void:
			say("por-boss-final", _pick(Words.WORDS["burnt again" if again else "first"], "first"))
			guard.perform("boss-final-count"))]
			+ _strikes([0, 1], again)
			+ [_beat_of(0.16, func() -> void:
				_end_scene()
				hides_hud = true
				_dark = 1.0
				_burst_light(Color.WHITE, 0.16), true),
			# White, black, and nothing at all.
			_beat_of(1.5, func() -> void: Sound.muffle(true), true),
			_beat_of(0.5, _burn), _beat_of(600.0, func() -> void: say("por-boss-final", _pick(Words.WORDS["ash"], "ash")))])
		return
	if not seen("blow"):
		_play([_beat_of(1.0), _beat_of(2.4, func() -> void: say("por-boss-final", _pick(Words.WORDS["burnt again"], "first")))]
			+ _strikes([0, 1, 2, 3, 4, 5, 6], false)
			+ [_beat_of(1.3, _stand_after),
			_beat_of(5.0, func() -> void: say("por-boss-final-surprise", _pick(Words.WORDS["greeting"], "greeting"))),
			_beat_of(0.1, _begin_fight)])
	else:
		_play([_beat_of(0.6)] + _strikes([1, 2], true) + [_beat_of(0.5, _stand_after)] + _full_stops(int(memory().get("tries", 1))))
	see("blow")


## The hall again, and the hero in it, whole: the light also closes the wounds of the way here.
func _stand_after() -> void:
	_end_scene()
	_dome()
	_burst_light(Color.WHITE, 0.35)
	run.feel.shake(0.5, 5.0)
	run._hero.hp = run._hero.max_hp
	run._hero.energy = run._hero.max_energy
	_health = run._hero.hp
	run.screen_fx.flash("fx-flash-heal")
	Sound.play("shield")
	SpriteLibrary.forget()
	SpriteLibrary.warm(Guard.sheets_of(1) + ["scene-arena-gvard-2"])


const POWER: Array[String] = ["scene-final-power-1-windup", "scene-final-power-2-strike", "scene-final-power-3-dome", "scene-final-power-4-pause",
	"scene-final-power-5-windup2", "scene-final-power-6-strike2", "scene-final-power-7-after"]
## How long each stays past its last frame, and how long it lasts for someone who knows it.
const LINGER: Array[float] = [0.0, 0.0, 1.0, 1.5, 0.2, 0.35, 1.6]
const BRIEF: Array[float] = [0.7, 1.3, 1.15, 0.0, 0.0, 0.0, 0.0]


## The pictures of the blow, one after another. Those already known are short, and a tap ends them.
func _strikes(which: Array, known: bool) -> Array:
	var beats := []
	for i: int in which:
		var data := SpriteLibrary.entry(POWER[i])
		var long: float = float(data["frames"]) / float(data["fps"]) + LINGER[i]
		beats.append(_beat_of(BRIEF[i] if known else long, _strike_of_power.bind(i, known), true) + ["known" if known else ""])
	return beats


func _strike_of_power(i: int, known: bool) -> void:
	_show_scene(POWER[i], false, i in [2, 6])
	SpriteLibrary.warm(POWER.slice(i + 1, i + 3))
	match i:
		0:
			Sound.play("guardrise")
		1:
			run._hud.hush()
			Sound.play("guardgather", 1.6)
			_due = [[0.42, func() -> void:
				Sound.play("guardstrike")
				Sound.play("explosion")
				_quake = 1.1]]
		2:
			Sound.play("shield")
			_quake = 0.8
			if not known:
				_seraph("dome")
		3:
			Sound.play("guardbreath")
			say("por-boss-final-surprise", _pick(Words.WORDS["held"], "held"))
		4:
			Sound.play("riftbreak")
			Sound.play("guardgather")
			run._hud.hush()
		5:
			Sound.play("bosswarn")
			_due = [[0.2, func() -> void:
				Sound.play("guardstrike")
				Sound.play("explosion")
				_quake = 1.0]]
		6:
			Sound.play("voidwind")
			run._hud.hush()


## He greets whoever comes back word by word, and every full stop is a blow. The last line is cut off
## by the first true one: nobody is safe here because someone is talking.
func _full_stops(tries: int) -> Array:
	var words: Array = (_pick(Words.STOPS, "stops") as Array).map(func(word: String) -> String: return word % tries if "%" in word else word)
	var rest: String = Words.CUT_OFF[clampi(int(memory().get("fell", 0)), 0, 4)]
	if int(memory().get("won", 0)) > 0 and randf() < 0.5:
		words = Words.STOPS_WON
		rest = Words.CUT_OFF_WON
	var beats := [_beat_of(0.25, func() -> void:
		_aloof = false
		guard.perform("boss-final-count"))]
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
	hides_hud = false
	_dawn = 1.6
	see("burnt")
	var hero: Node2D = run._hero
	hero.hide()
	Sound.play("voidwind")
	run.effect("fx-part-burst-feathers", hero.position + Vector2(0, -14))
	run._lay("dec-body-ash", hero.position)
	memory()["met"] = true
	SaveGame.save()
	hero.last_blow = NAME
	hero.aegis = false
	hero._shield_left = 0.0
	hero.hp = 0.0
	hero._fall_if_spent()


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
	_aloof = false
	guard.staged = false
	guard.halt()
	run._hud.banner("ui-hud-warning")
	Sound.play("bossroar")
	SpriteLibrary.warm(Guard.sheets_of(2) + ["boss-final-cut12"])


## The hall stands, nothing hurts, and the guard changes. "turn" is how far into the change the hall
## itself is changed with him.
func _change(sprite: String, seconds: float, form: int, moment: String, then := Callable()) -> void:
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
			_speak(moment, _face())
			Sound.play("guardlaugh" if form == 2 else "guardlaughs")),
		_beat_of(0.7, then)])


func _to_second() -> void:
	_change("boss-final-cut12", 1.75, 2, "p2", func() -> void:
		_resume(["boss-final-cut23", "scene-arena-gvard-3"] + Guard.sheets_of(3)))


func _to_third() -> void:
	_change("boss-final-cut23", 3.4, 3, "p3", func() -> void:
		_resume(["scene-dim-smash", Skins.scene("scene-dim-smash", run._hero.id), "fx-ui-hand-hit"]))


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
	run._hero.shield(3.4)
	SpriteLibrary.warm(["fx-dim-frame", "bg-dim", "fx-mode-switch", Skins.strip(run._hero.id, "fall-hit")])
	_play([_beat_of(0.9, func() -> void:
		guard.act("blink")
		run.effect("room-dim-portal-in", run._hero.position + Vector2(0, -30))
		Sound.play("teleport")
		_speak("squeeze")),
		_pass("eye"),
		_beat_of(0.45, func() -> void:
			hides_hud = false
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
	hero.shield(2.4)
	_play([_pass("bones"),
		_beat_of(0.7, func() -> void:
			hides_hud = false
			_squeeze = -1.0
			run.feel.shake(0.45, 6.0)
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
	run._hero.shield(4.5)
	_play([_beat_of(0.65, func() -> void:
		guard.act("cut")
		if not seen("break"):
			say(_face(), _pick(Words.WORDS["break"], "break"))
		else:
			_mutter((_pick(Words.WORDS["break"], "break") as Array)[0])),
		_beat_of(1.1, func() -> void:
			hud = "broken"
			hud_time = 0.0
			_burst_light(Color(1.0, 0.7, 0.95), 0.25)
			run.feel.shake(0.6, 6.0)
			Sound.play("sword")
			Sound.play("explosion")),
		_pass("smash", Vector2(0.62, 0.42)),
		_beat_of(0.0, func() -> void:
			hides_hud = false
			# His words would lie over the way.
			run._hud.hush()
			_frame_kind = "side"
			_frame_time = 0.0
			SpriteLibrary.warm(["scene-dim-drop", Skins.scene("scene-dim-drop", run._hero.id), "fall-eye-idle", "fall-eye-blink", "bg-fall-space"])
			_enter_world(SideWorld.new(), _to_fall, not seen("break")), true)])


func _to_fall() -> void:
	_play([_pass("drop", Vector2(0.5, 0.66), true),
		_beat_of(0.0, func() -> void:
			hides_hud = false
			_frame_kind = "fall"
			_frame_time = 0.0
			SpriteLibrary.warm(["scene-dim-return", "scene-arena-gvard-3", Skins.strip(run._hero.id, "fall-out")])
			_enter_world(FallWorld.new(), _to_hall, not seen("break")), true)])


func _to_hall() -> void:
	see("break")
	_play([_pass("pupil", Vector2(0.5, 0.5), true),
		_beat_of(Passage.LANDS, func() -> void:
			hides_hud = false
			_frame_time = -1.0
			# Until the feet are on the floor it is the passage that draws the hero.
			run._hero.visible = false
			run._hero.position = Vector2(240, 230)
			run._hero.shield(2.8)
			guard.position = Vector2(240, 128)
			hud = "restored"
			hud_time = 0.0),
		_beat_of(0.5, func() -> void:
			run.feel.shake(0.6, 8.0)
			run.feel.stop(0.12)
			run.effect("fx-wall-slam", run._hero.position).scale = Vector2.ONE * 2.0),
		_beat_of(0.5, func() -> void:
			run._hero.visible = true
			Sound.play("levelup")),
		_beat_of(0.1, func() -> void:
			hud = ""
			_resume(["boss-final-cut34", "scene-arena-gvard-4"] + Guard.sheets_of(4)))])


# --- the victory that is none ---

## He dies as he will die, his bar is empty, and the screen of a victory comes up, the very same. The
## app shows it and takes it down again (game/false_end.gd); the hall waits behind it.
func _false_victory() -> void:
	guard.staged = true
	guard.halt()
	clear()
	run._hero.shield(60.0)
	_bark.clear()
	var known := seen("victory")
	SpriteLibrary.warm(["boss-final-death", "boss-final-cut34", "scene-arena-gvard-4"])
	_play([_beat_of(1.75, _die),
		_beat_of(2.0, func() -> void:
			guard.hide()
			run._hud.banner("ui-hud-clear")
			Sound.play("levelup")),
		_beat_of(600.0, func() -> void:
			see("victory")
			run._controls.release()
			run.feigned.emit(known), true)])


func _die() -> void:
	run.feel.stop(0.3)
	guard.perform("boss-final-death")
	# From the white of it on.
	guard._sprite.set_frame_and_progress(3, 0.0)
	_burst_light(Color.WHITE, 0.5)
	Sound.play("bossfree")
	Sound.play("guarddeath")


## He has climbed out: the hall again, and what he has left of it.
func unmasked() -> void:
	_beats.clear()
	_beat = []
	_dark = 1.0
	_dawn = 2.2
	guard.show()
	guard.position = Vector2(240, 128)
	_refill = 0.0
	_change("boss-final-cut34", 2.3, 4, "p4 again" if seen("p4") else "p4", _after_power)
	see("p4")


func _after_power() -> void:
	guard.position = Vector2(240, 128)
	# The long shield of the scenes ends here: only a moment to look round is left of it.
	run._hero._shield_left = 1.6
	_refill = -1.0
	var holes: Array[Vector2i] = []
	for cell: Array in Omen.masks()["holes"]:
		holes.append(Vector2i(int(cell[0]), int(cell[1])))
	run._room.open_pits(holes)
	run._hero.position = run._room.free_near(Vector2(240, 214))
	_resume(["boss-final-death", "scene-end-crystal"] + MANGLED.values())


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
		say(_face(), _pick(Words.WORDS["splices"], "splices"))),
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
			toll.bar = bar_share
			toll.thrown = 1
			_rule(toll).z_index = 6)
		+ _splice(Vector2(240, 214), Vector2(240, 128), "boss-final-atk", 1.75, func() -> void:
			_lay({"kind": "cuts1", "position": Vector2(240, 144), "damage": guard.damage * 0.8, "sound": "sword"}))
		+ [_beat_of(0.6, _black, true),
		_beat_of(3.2, func() -> void:
			_dark = 0.0
			_put_at(Vector2(240, 200), Vector2(240, 128))
			guard.bare()
			guard.open(3.2)),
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

## What is left when the armour is gone: the broken one of the beginning, before the mask.
const MANGLED := {"scream": "boss-final-mscream", "stagger": "boss-final-mstagger", "drag": "boss-final-mdrag", "knee": "boss-final-mknee",
	"push": "boss-final-mpush", "crawl": "boss-final-mcrawl", "reach": "boss-final-mreach", "lie": "boss-final-mlie"}
const BROKEN := "por-mangled"
## The feet of these drawings stand this high over the foot of the canvas.
const BARE_SOLES := 10.0
## So close he comes, and so close a hand can reach him.
const NEAR := 46.0
var _man: AnimatedSprite2D
## Pixels a second he makes towards the hero, and whether a hand was held out to him.
var _pace := 0.0
var _touched := false
## Thoughts still to come, the one on show among them.
var _thoughts := 0
var _helper: AnimatedSprite2D
## The light he lies in.
var _pool: Array = []


## The monster comes apart, and someone small is left standing in it. Nothing hurts any more; the
## hero may walk, and may go to him. It ends by itself.
func _fall() -> void:
	guard.staged = true
	guard.halt()
	clear()
	run._hero.shield(90.0)
	_bark.clear()
	memory()["won"] = int(memory().get("won", 0)) + 1
	memory().erase("spots")
	var known := seen("fallen")
	see("fallen")
	var slow := 0.62 if known else 1.0
	SpriteLibrary.warm(MANGLED.values() + ["scene-end-crystal", "npc-oph-idle"])
	_play([_beat_of(1.05, _die),
		_beat_of(1.5, _shed_all),
		_beat_of(1.9 * slow, func() -> void:
			unveiled = false
			quiet = true
			run._controls.release()
			run._controls.hub = true
			run._controls.set_action("")
			# The hall grows small round the two of them.
			var closer: float = 1.35
			_closer = run._camera.create_tween()
			_closer.tween_property(run._camera, "zoom", Vector2.ONE * closer, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_pose_man("stagger")),
		_beat_of(3.6 * slow, func() -> void:
			say(BROKEN, _pick(Words.WORDS["end face"], "end face"))
			_pose_man("drag")
			_pace = 15.0),
		# He goes down the way he once got up.
		_beat_of(1.25, func() -> void:
			_pace = 0.0
			_pose_man("knee", true)
			Sound.play("guardbreath")),
		_beat_of(1.25, func() -> void:
			_pose_man("push", true)
			Sound.play("bonebreak")),
		_beat_of(3.4 * slow, func() -> void:
			say(BROKEN, _pick(Words.WORDS["end gate"], "end gate"))
			_pose_man("crawl")
			_pace = 11.0),
		_beat_of(3.0 * slow, func() -> void:
			_pace = 0.0
			_pose_man("reach")
			_come_down()
			_seraph("end")),
		_beat_of(3.2 * slow, func() -> void: say(BROKEN, _pick(Words.WORDS["end light"], "end light"))),
		_beat_of(3.0, func() -> void:
			_pose_man("lie")
			say(BROKEN, _pick(Words.WORDS["end warm" if _touched else "end last"], "end last"))),
		_beat_of(2.4, _to_ash),
		_beat_of(1.0, func() -> void:
			_dawn = -1.1
			_dark = 0.01),
		_beat_of(90.0, func() -> void:
			_dawn = 2.0
			focus = Vector2.INF
			Sound.muffle(false)
			_show_scene("scene-end-crystal", false, true)
			_think(Words.HEART_AGAIN if known else Words.HEART), true),
		_beat_of(0.4, func() -> void: run.finish_heart(), true)])


## Words of nobody: what goes through the hero's head. The scene stays until the last of them.
func _think(lines: Array) -> void:
	run._hud.say(lines.map(func(line: String) -> Array: return ["", "", line]))
	_thoughts = lines.size() + 1


func _step_thoughts() -> void:
	if _thoughts == 0:
		return
	var left: int = run._hud.lines_left()
	if left < _thoughts:
		_thoughts = left
		if left > 0:
			Sound.play("heartbeat")
		else:
			_beat_left = minf(_beat_left, 1.6)


## Armour, crown and arms: all of it was only put on.
func _shed_all() -> void:
	var at := guard.position
	guard.hide()
	_burst_light(Color.WHITE, 0.45)
	run.feel.shake(0.7, 6.0)
	Sound.play("guardscream")
	Sound.play("bonebreak")
	Sound.muffle(true)
	_man = AnimatedSprite2D.new()
	_man.sprite_frames = SpriteLibrary.animations(MANGLED, ["scream", "knee", "push"])
	_man.offset.y = BARE_SOLES - SpriteLibrary.frame(MANGLED["scream"]).get_height() / 2.0
	_man.position = at
	_man.scale = Vector2.ONE * 1.12
	_man.modulate = Color(1.2, 1.18, 1.25)
	run._world.add_child(_man)
	_pose_man("scream")
	for burst: String in ["fx-part-burst-feathers", "fx-part-burst-crystals", "fx-part-burst-feathers"]:
		run.effect(burst, at + Vector2(randf_range(-34, 34), randf_range(-70, -30))).scale = Vector2.ONE * 1.6
	for row: Array in [["chest", Vector2(-46, 22)], ["helm", Vector2(38, 30)], ["pauldron", Vector2(-84, -6)], ["pauldron", Vector2(82, 2)]]:
		_drop_piece("boss-final-armor-" + row[0], at, at + row[1])
	focus = at + Vector2(0, 6)
	run.lights.lamp(at, 92.0, Color("b9a2ff"), 0.42)
	_pool = run.lights._lamps[-1]


## A piece of him flies off, falls, and its light goes out.
func _drop_piece(sprite: String, from: Vector2, to: Vector2) -> void:
	var piece := Sprite2D.new()
	piece.texture = SpriteLibrary.frame(sprite, 2)
	piece.scale = Vector2.ONE * 0.5
	piece.position = from + Vector2(0, -56)
	piece.z_index = 1
	run._world.add_child(piece)
	var spin := randf_range(-4.0, 4.0)
	var fall := piece.create_tween()
	fall.tween_method(func(t: float) -> void:
		piece.position = from.lerp(to, t) + Vector2(0, -56.0 * (1.0 - t) - sin(t * PI) * 34.0)
		piece.rotation = spin * t, 0.0, 1.0, 0.62)
	fall.tween_callback(func() -> void:
		piece.z_index = -1
		Sound.play("rockfall")
		run.effect("fx-part-burst-crystals", to).scale = Vector2.ONE * 0.6)
	fall.tween_interval(0.5 + randf() * 0.6)
	fall.tween_callback(func() -> void: piece.texture = SpriteLibrary.frame(sprite, 0))


func _pose_man(name: String, backwards := false) -> void:
	if backwards:
		_man.play_backwards(name)
	else:
		_man.play(name)


## He drags himself to the hero, and sees who comes to him.
func _step_man(delta: float) -> void:
	if not is_instance_valid(_man):
		return
	var hero: Node2D = run._hero
	var gap := hero.position - _man.position
	if _man.animation in [&"stagger", &"drag", &"crawl"] and absf(gap.x) > 6:
		_man.flip_h = gap.x < 0
	if _pace > 0 and gap.length() > NEAR:
		# A step, and a rest.
		var step := gap.normalized() * _pace * delta * (0.5 + absf(sin(_time * 3.0)))
		# Round the holes he has made himself.
		for turn: float in [0.0, 0.9, -0.9, 1.6, -1.6]:
			var next := _man.position + step.rotated(turn)
			if not run._room.pit(next + step.rotated(turn).normalized() * 9.0):
				_man.position = next
				break
	if _man.animation in [&"reach", &"lie"] and gap.length() < NEAR:
		_touched = true
	if focus != Vector2.INF:
		var middle: Vector2 = (_man.position * 0.68 + hero.position * 0.32).clamp(Vector2(130, 70), Vector2(350, 215))
		if is_instance_valid(_helper):
			# The great one over them has to be seen whole.
			middle = Vector2(middle.x, _man.position.y - 42.0)
		focus = focus.lerp(middle, minf(delta * 2.0, 1.0))
	guard.position = _man.position
	_pool[0] = _man.position
	if is_instance_valid(_helper):
		_helper.position.y += sin(_time * 2.0) * 4.0 * delta


## The one who once stood beside him.
func _come_down() -> void:
	_helper = AnimatedSprite2D.new()
	_helper.sprite_frames = SpriteLibrary.animations({"idle": "npc-oph-idle"})
	_helper.play(&"idle")
	# As great as the guard himself was: he fills the dark over the two of them.
	_helper.scale = Vector2.ONE * 2.6
	_helper.position = _man.position + Vector2(-16 if _man.flip_h else 16, -84)
	_helper.modulate = Color(1.2, 1.15, 1.0, 0.0)
	_helper.z_index = -1
	run._world.add_child(_helper)
	_helper.create_tween().tween_property(_helper, "modulate:a", 1.0, 0.9)
	run.lights.flash(_helper.position, Color("ffe9a8"))
	Sound.play("holy")


func _to_ash() -> void:
	run._hud.hush()
	Sound.play("guarddeath")
	var dust := ShaderMaterial.new()
	dust.shader = ASH
	_man.material = dust
	_man.pause()
	var going := _man.create_tween()
	going.tween_method(func(share: float) -> void: dust.set_shader_parameter("gone", share), 0.0, 1.0, 1.7)
	going.tween_callback(_man.hide)
	run._lay("dec-body-ash", _man.position)
	run.effect("fx-part-burst-feathers", _man.position + Vector2(0, -20))
	if is_instance_valid(_helper):
		_helper.create_tween().tween_property(_helper, "modulate:a", 0.0, 2.2)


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
	_bark_of("died")
	Sound.play("guardlaugh" if guard.phase < 3 else "guardlaughs")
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
	_due.clear()
	_scene = [sprite, Skins.scene(sprite, run._hero.id) if with_hero else ""]
	_scene_time = 0.0
	_scene_loop = loop
	hides_hud = true


func _end_scene() -> void:
	_scene = []
	_due.clear()
	hides_hud = false


## A tap turns down a scene already known.
func tap(_at: Vector2) -> bool:
	if _thoughts > 0:
		if not run._hud.finish():
			run._hud.next_line()
		return true
	if _beat.size() < 4 or _beat[3] != "known" or _beat_time < 0.25:
		return false
	_beat = []
	while not _beats.is_empty() and _beats[0].size() > 3 and _beats[0][3] == "known":
		_beats.pop_front()
	return true


func _cover(sprite: String, frame: int, tint := Color.WHITE) -> void:
	var picture := SpriteLibrary.frame(sprite, frame)
	var size := _view.size
	var large := size.y / 270.0
	if _quake > 0 and Meta.setting("shake"):
		_view.draw_set_transform(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _quake * 7.0)
	# Wider screens see the same picture, dim, behind the whole one.
	if size.x > 482.0 * large:
		var wide := size.x / 480.0
		_view.draw_texture_rect(picture, Rect2(0, (size.y - 270.0 * wide) / 2.0, size.x, 270.0 * wide), false, tint * Color(0.35, 0.35, 0.4))
	_view.draw_texture_rect(picture, Rect2((size.x - 480.0 * large) / 2.0, 0, 480.0 * large, size.y), false, tint)
	_view.draw_set_transform(Vector2.ZERO)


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
	if not _bark.is_empty() and not hides_hud:
		_draw_bark()
	if _flash > 0:
		_view.draw_rect(Rect2(Vector2.ZERO, size), Color(_flash_color, _flash_color.a * minf(_flash * 4.0, 1.0)))
