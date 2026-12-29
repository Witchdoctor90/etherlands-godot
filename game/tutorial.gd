extends Control
## The guided run: ten fixed rooms, one lesson each. A prompt comes up, is read and goes
## away, the dark leaves only its target lit, the door opens afterwards, and a mistake
## winds the last moments back and starts the lesson over.

const Room := preload("res://game/room.gd")
const Dummy := preload("res://game/dummy.gd")
const Meta := preload("res://game/meta.gd")
const Frame := preload("res://ui/frame.gd")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")

const LESSONS: Array[String] = ["move", "dash", "energy", "chest", "elements", "pact", "trial", "boss", "parts", "final"]
const TITLES := {"move": "MOVE AND SHOOT", "dash": "DASH", "energy": "ENERGY AND WEAPONS", "chest": "CHESTS",
	"elements": "ELEMENTS", "pact": "BETS", "trial": "TRIALS", "boss": "BOSS ATTACKS", "parts": "BOSS PARTS", "final": "THE TEST"}
## The middle of a room, where the thing of its lesson stands.
const CENTER := Room.SIZE / 2
## Essence for the first time through.
const REWARD := 100
## Frames kept for the rewind, and how many are taken back in one.
const HISTORY := 120
const BACK := 2
const SPOT_SHADER := """
shader_type canvas_item;
uniform vec2 area;
uniform vec3 first;
uniform vec3 second;
uniform float dim;
void fragment() {
	vec2 at = UV * area;
	float lit = max(1.0 - smoothstep(first.z, first.z + 10.0, distance(at, first.xy)),
		1.0 - smoothstep(second.z, second.z + 10.0, distance(at, second.xy)));
	COLOR = vec4(0.02, 0.01, 0.06, dim * (1.0 - lit));
}
"""
const GREY_SHADER := """
shader_type canvas_item;
uniform sampler2D seen_screen : hint_screen_texture, filter_nearest;
void fragment() {
	vec3 seen = texture(seen_screen, SCREEN_UV).rgb;
	float grey = dot(seen, vec3(0.3, 0.59, 0.11));
	float line = mod(floor(FRAGCOORD.y / 3.0), 2.0) * 0.07;
	COLOR = vec4(mix(seen, vec3(grey * 0.8, grey * 0.9, grey * 1.15), 0.9) - line, 1.0);
}
"""

var run: Node
## Speed of foes and their shots while the lesson waits for the player.
var pace := 1.0
var rewinding := false

var _lesson := 0
var _step := 0
var _steps: Array = []
var _shown := 0.0
var _clock := 0.0
var _failures := 0
var _taken := 0.0
var _hurt_wait := -1.0
var _history: Array = []
var _ghosts: Array = []
var _start := Vector2.ZERO
var _done := false
## How long the last words stand before the hall comes back.
var _over_left := 4.0
## Things a lesson counts.
var _dodged := {}
var _fire_wait := 0.0
var _marker: Node2D
var _turret: Node2D
var _reactions := 0
var _from_slot := 0
var _read := false
var _stage := 0
var _attacks := 0
## The boss's health before the player's strike is asked for.
var _from_hp := 0.0
var _dim := 0.0
var _spot := ColorRect.new()
var _grey := ColorRect.new()
var _words := Control.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: ColorRect in [_spot, _grey]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material_ := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = SPOT_SHADER if layer == _spot else GREY_SHADER
		material_.shader = shader
		layer.material = material_
		add_child(layer)
	_grey.hide()
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.draw.connect(_draw_words)
	add_child(_words)


## The rooms of the run, in a row from left to right.
static func rooms() -> Dictionary:
	var cells := {}
	for i in LESSONS.size():
		var type: String = {"chest": "chest", "pact": "start"}.get(LESSONS[i], "lesson")
		cells[Vector2i(i, 0)] = {"type": type, "doors": [Vector2i.RIGHT] if i < LESSONS.size() - 1 else [],
			"cleared": true, "visited": false, "used": false, "plan": "open"}
	return cells


## Called when the hero walks into the room of a lesson.
func begin(lesson: int) -> void:
	_lesson = lesson
	_failures = 0
	_start = run.hero().position
	_set_up()


func lesson() -> String:
	return LESSONS[_lesson]


func finished() -> bool:
	return _done


func _set_up() -> void:
	var hero: Node2D = run.hero()
	_step = 0
	_shown = _clock
	_stage = 0
	_attacks = 0
	_read = false
	_dodged.clear()
	_history.clear()
	_taken = hero.taken
	_hurt_wait = -1.0
	_marker = null
	_turret = null
	pace = 1.0
	hero.hp = hero.max_hp
	hero.energy = hero.max_energy
	run._room.set_locked(true)
	_steps = call("_" + lesson())


## One step: what to say, what to light, when it is over. "hold" keeps the dark on.
func _say(words: String, over: Callable, lit := Callable(), hold := false) -> Dictionary:
	return {"say": words, "over": over, "lit": lit, "hold": hold}


# --- lessons ---

func _move() -> Array:
	_marker = run._sprite("cr-circle", CENTER)
	_marker.offset = Vector2.ZERO
	return [
		_say("Drag on the left side of the screen to walk to the mark.",
			func() -> bool: return run.hero().position.distance_to(_marker.position) < 18,
			func() -> Array: return [_world(_marker.position, 22), [Vector2(size.x * 0.16, size.y * 0.72), 56.0]], true),
		_say("Hold the attack button. Your hero aims by itself.",
			func() -> bool: return _stage == 1 and run.enemies().is_empty(),
			func() -> Array: return [[run._controls.on_screen(run._controls._attack_center()), 40.0], _foe()]),
	]


func _dash() -> Array:
	_turret = run._sprite("pr-statue-gargoyle", CENTER)
	_fire_wait = 1.2
	return [
		_say("A statue spits at you. Dash through two bolts: nothing hurts mid-dash.",
			func() -> bool: return _dodged.size() >= 2,
			func() -> Array: return [[run._controls.on_screen(run._controls._button_center()), 32.0], _world(_turret.position, 26)]),
	]


func _energy() -> Array:
	var hero: Node2D = run.hero()
	if hero.weapons[1] == "":
		hero.give("st-32")
	else:
		hero.equip("st-32")
	hero.energy = 0.0
	run.loot.drop("it-orb-blue", CENTER + Vector2(-32, 0))
	run.loot.drop("it-orb-blue", CENTER + Vector2(32, 0))
	return [
		_say("This staff drinks energy and yours is empty. Walk over the blue orbs.",
			func() -> bool: return hero.energy >= 10.0,
			func() -> Array: return [_world(CENTER + Vector2(-32, 0), 20), _world(CENTER + Vector2(32, 0), 20)], true),
		_say("You carry two weapons. Tap the weapon key to swap them.",
			func() -> bool: return hero.slot != _from_slot,
			func() -> Array: return [[run._controls.on_screen(run._controls._swap_center()), 30.0]], true),
		_say("Now take the foe down with either of them.",
			func() -> bool: return _stage == 1 and run.enemies().is_empty(),
			func() -> Array: return [_foe()]),
	]


func _chest() -> Array:
	var info: Dictionary = run.cells[run.at]
	return [
		_say("Stand by the chest. The attack button turns into (!): press it.",
			func() -> bool: return info["used"],
			func() -> Array: return [_world(run._feature.position, 28), [run._controls.on_screen(run._controls._attack_center()), 40.0]], true),
		_say("Loot! Stand by a weapon to compare it with yours, (!) takes it. Then leave.",
			func() -> bool: return _clock - _shown > 4.0,
			Callable()),
	]


func _elements() -> Array:
	var hero: Node2D = run.hero()
	hero.weapons[hero.slot] = ""
	hero.equip("st-32")
	hero.weapons[1 - hero.slot] = "st-04"
	var dummy := Dummy.new()
	run._add_enemy(dummy)
	dummy.stand(CENTER)
	_reactions = run.reacted
	return [
		_say("Water and fire react. Soak the dummy, swap, then burn it.",
			func() -> bool: return run.reacted > _reactions,
			func() -> Array: return [[run._controls.on_screen(run._controls._swap_center()), 30.0], _foe()]),
		_say("That was a reaction: extra harm. Every pair of elements does its own thing.",
			func() -> bool: return _clock - _shown > 4.0,
			func() -> Array: return [_foe()]),
	]


func _pact() -> Array:
	return [
		_say("A bookie takes bets on you. Stand by him and press (!).",
			func() -> bool: return _read,
			func() -> Array: return [_world(run.pact.spot() if run.pact.spot() != null else run.hero().position, 24), [run._controls.on_screen(run._controls._attack_center()), 40.0]], true),
		_say("Win a bet: more essence. Lose it: only the bonus is gone.",
			func() -> bool: return _clock - _shown > 4.0),
	]


func _trial() -> Array:
	run.trials.kind = "clean"
	run.trials._taken = run.hero().taken
	_fire_wait = 3.0
	return [
		_say("A trial: its goal is at the top of the screen. Take no hit.",
			func() -> bool: return _stage == 1 and run.enemies().is_empty(),
			func() -> Array: return [[Vector2(size.x / 2, 16), 46.0], _foe()]),
		_say("Trial won. A met trial fills the chest of the room with more.",
			func() -> bool: return _clock - _shown > 4.0),
	]


## The fights against bosses are taken on with the hero's own weapon, a staff at the side.
func _arm() -> void:
	var hero: Node2D = run.hero()
	hero.equip(Data.heroes[hero.id]["weapon"])
	hero.weapons[1 - hero.slot] = "st-04"


func _boss() -> Array:
	_arm()
	_summon("mini-dungeon", "mini", 2000.0, ["charge"])
	return [
		_say("A boss flashes before it strikes. Get out of its charge.",
			func() -> bool: return _attacks >= 1,
			func() -> Array: return [_foe(), [run._controls.on_screen(run._controls._button_center()), 32.0]]),
		_say("Dodged! Now strike it once.",
			_struck,
			func() -> Array: return [_foe()]),
	]


## One strike that gets through ends the lesson, and the boss with it.
func _struck() -> bool:
	var boss: Node2D = run._boss
	if boss != null and boss.hp >= _from_hp:
		return false
	if boss != null:
		boss.hp = 0.0
	return true


func _parts() -> Array:
	_arm()
	_summon("golem", "boss", 260.0, ["ring"])
	var boss: Node2D = run._boss
	boss.speed = 0.0
	boss._timer = 100000.0
	run._raise_parts(boss)
	return [
		_say("Its crystals shield it. Break them first.",
			func() -> bool: return run._boss == null or run._boss.parts == 0,
			func() -> Array: return [_foe(), _foe(1)]),
		_say("The armour is gone. Finish it.",
			func() -> bool: return run._boss == null,
			func() -> Array: return [_foe()]),
	]


func _final() -> Array:
	_arm()
	_summon("mini-dungeon", "mini", 420.0, ["charge", "ring"])
	return [
		_say("All together now: watch, dash, strike.",
			func() -> bool: return run._boss == null),
	]


func _summon(id: String, type: String, health: float, moves: Array) -> void:
	run._spawn_boss(type, id)
	var boss: Node2D = run._boss
	boss.max_hp = health
	boss.hp = health
	boss._cap = health
	boss._budget = health
	boss.damage = 6.0
	boss.position = run._room.free_near(CENTER)
	boss.rage_at = -1.0
	boss._moves = PackedStringArray(moves)
	boss.planned = false
	run._boss_entrance()


func _weakling(at: Vector2, id := "skeleton") -> void:
	run._summon(id, at)
	var foe: Node2D = run.enemies().back()
	foe.damage = 4.0
	foe.speed *= 0.6


# --- every frame ---

func step(delta: float) -> void:
	if rewinding:
		_wind_back()
		return
	_clock += delta
	if _done:
		_over_left -= delta
		if _over_left <= 0:
			_over_left = INF
			run.tutorial_ended.emit()
		_words.queue_redraw()
		return
	_record()
	# The card waits, unread, while a trial's own words are up.
	if run.trials.notice_left > 0:
		_shown += delta
	var hero: Node2D = run.hero()
	# The rewind is the price of a mistake; death is not.
	if hero.taken > _taken:
		_taken = hero.taken
		hero.hp = hero.max_hp
		# Once the boss's attack is dodged, a scratch no longer costs anything.
		if (lesson() in ["dash", "trial"] or lesson() == "boss" and _step == 0) and _hurt_wait < 0:
			_hurt_wait = 0.3
	if _hurt_wait >= 0:
		_hurt_wait -= delta
		if _hurt_wait < 0:
			_begin_rewind()
			return
	_run_lesson(delta)
	if _step < _steps.size():
		var now: Dictionary = _steps[_step]
		if now["over"].call():
			_step += 1
			_shown = _clock
			_from_slot = hero.slot
			Sound.play("quest")
			if _step >= _steps.size():
				_complete()
	_light(delta)


func _run_lesson(delta: float) -> void:
	var hero: Node2D = run.hero()
	pace = 1.0
	match lesson():
		"move":
			if _step == 1 and _stage == 0:
				_stage = 1
				_marker.hide()
				_weakling(CENTER)
		"dash":
			_volleys(delta)
		"energy":
			if _step == 0:
				_from_slot = hero.slot
			if _step == 2 and _stage == 0:
				_stage = 1
				_weakling(CENTER)
			if _step == 2:
				hero.energy = maxf(hero.energy, 30.0)
		"elements":
			hero.energy = hero.max_energy
		"trial":
			if _step == 1:
				run.trials.finish()
			_fire_wait -= delta
			if _stage == 0 and _fire_wait <= 0:
				_stage = 1
				for y: float in [-44.0, 44.0]:
					_weakling(CENTER + Vector2(0, y))
		"boss", "final":
			_count_attacks()
			hero.energy = maxf(hero.energy, hero.max_energy * 0.5)
		"parts":
			hero.energy = maxf(hero.energy, hero.max_energy * 0.5)


## The boss lesson asks for one attack to be got through unhurt.
func _count_attacks() -> void:
	var boss: Node2D = run._boss
	if boss == null or lesson() == "final":
		return
	if _step == 0:
		_from_hp = boss.hp
	var busy: bool = not boss._waves.is_empty()
	if busy:
		_stage = 1
	elif _stage == 1:
		_stage = 0
		_attacks += 1
	# A warned attack is shown slowly to whoever has failed it twice.
	if _failures >= 2 and (busy or boss._timer < 0.6):
		pace = 0.55


## The statue of the dash lesson, and the slowing of the bolt that is about to land.
func _volleys(delta: float) -> void:
	var hero: Node2D = run.hero()
	var chest: Vector2 = hero.position + Vector2(0, -4)
	var near := false
	for shot: Node2D in run._enemy_shots:
		var gap := shot.position.distance_to(chest)
		if gap < 46:
			near = true
		if gap < 18 and hero.dashing():
			_dodged[shot.get_instance_id()] = true
	if near and not hero.dashing():
		pace = 0.2 if _failures >= 2 else 0.35
	_fire_wait -= delta * pace
	if _fire_wait <= 0 and _step == 0:
		_fire_wait = 1.6
		var from: Vector2 = _turret.position + Vector2(-8, -10)
		run._add_enemy_shot("proj-e-bone-fly", from, from.direction_to(chest), 110.0, 5.0, "", "Statue")
		Sound.play("magic")


func _complete() -> void:
	pace = 1.0
	run._room.set_locked(false)
	run.trials.finish()
	if _lesson < LESSONS.size() - 1:
		return
	_done = true
	if not SaveGame.data.get("tutorial_done", false):
		SaveGame.data["tutorial_done"] = true
		Meta.give("essence", REWARD)
		SaveGame.save()
	Sound.play("achievement")


## The "!" was pressed by the pact scroll.
func read_pact() -> void:
	_read = true


# --- the rewind ---

func _record() -> void:
	var hero: Node2D = run.hero()
	var shots: Array = []
	for shot: AnimatedSprite2D in run._enemy_shots:
		shots.append([shot.sprite_frames.get_frame_texture(shot.animation, shot.frame), shot.position, shot.rotation])
	var foes: Array = run.enemies().map(func(foe: Node2D) -> Array: return [foe, foe.position])
	_history.append([hero.position, foes, shots])
	if _history.size() > HISTORY:
		_history.pop_front()


func _begin_rewind() -> void:
	rewinding = true
	_failures += 1
	_grey.show()
	_spot.hide()
	for shot: Node2D in run._enemy_shots:
		shot.queue_free()
	run._enemy_shots.clear()
	run._clear_tells()
	run._controls.release()
	Sound.play("roll")
	Sound.play("magic")


func _wind_back() -> void:
	for i in BACK - 1:
		if _history.size() > 1:
			_history.pop_back()
	if _history.is_empty():
		_restart()
		return
	var frame: Array = _history.pop_back()
	run.hero().position = frame[0]
	for entry: Array in frame[1]:
		if is_instance_valid(entry[0]):
			entry[0].position = entry[1]
	_ghosts = frame[2]
	_words.queue_redraw()
	if _history.is_empty():
		_restart()


## Everything of the lesson is taken away and laid out again.
func _restart() -> void:
	rewinding = false
	_ghosts = []
	_grey.hide()
	_spot.show()
	for foe: Node2D in run.enemies():
		foe.queue_free()
	run._enemies.clear()
	run._boss = null
	run._clear_tells()
	run.combat.clear()
	run.loot.clear()
	if _turret:
		_turret.queue_free()
	if _marker:
		_marker.queue_free()
	run.hero().position = _start
	_set_up()


# --- what is seen ---

func _world(point: Vector2, radius: float) -> Array:
	var on_screen: Transform2D = run._world.get_global_transform_with_canvas()
	return [on_screen * (point + Vector2(0, -8)), radius * on_screen.get_scale().x]


## A circle over the nth foe, or nowhere.
func _foe(n := 0) -> Array:
	var foes: Array = run.enemies()
	if n >= foes.size():
		return [Vector2(-200, -200), 0.0]
	return _world(foes[n].position, maxf(foes[n].radius * 2.2, 20.0))


func _light(delta: float) -> void:
	var lit: Array = []
	var want := 0.0
	if _step < _steps.size():
		var now: Dictionary = _steps[_step]
		if now["lit"].is_valid():
			lit = now["lit"].call()
			# The dark stays while the lesson waits, and otherwise only introduces the step.
			want = 0.62 if now["hold"] or _clock - _shown < 2.0 or pace < 1.0 else 0.0
	_dim = move_toward(_dim, want, delta * 3.0)
	var shade: ShaderMaterial = _spot.material
	shade.set_shader_parameter("area", size)
	for i in 2:
		var circle: Array = lit[i] if i < lit.size() else [Vector2(-200, -200), 0.0]
		shade.set_shader_parameter("first" if i == 0 else "second", Vector3(circle[0].x, circle[0].y, circle[1]))
	shade.set_shader_parameter("dim", _dim)
	_words.queue_redraw()


func _draw_words() -> void:
	var middle := size.x / 2
	if rewinding:
		for ghost: Array in _ghosts:
			var at: Vector2 = run._world.get_global_transform_with_canvas() * ghost[1]
			_words.draw_set_transform(at, ghost[2], Vector2(1.5, 1.5))
			_words.draw_texture(ghost[0], -ghost[0].get_size() / 2)
		_words.draw_set_transform(Vector2.ZERO)
		_line(Vector2(middle, 62), "<< REWIND", 24, Color("aef4ff"))
		return
	var words: String = "Tutorial complete! +%d essence" % REWARD if _done else \
		(_steps[_step]["say"] if _step < _steps.size() else "Well done. Go through the door on the right.")
	var alpha := 1.0 if _done else _card_alpha(words)
	if alpha <= 0:
		return
	var wide := 270.0
	var height := FONT.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, wide - 20, 10).y
	var area := Rect2(middle - wide / 2, 46.0 if run._boss else 34.0, wide, height + Frame.BAR_HEIGHT + 10)
	Frame.draw(_words, area, "%d/%d  %s" % [_lesson + 1, LESSONS.size(), TITLES[lesson()]], Color("ffe45e"), alpha)
	_words.draw_multiline_string(FONT, Vector2(area.position.x + 10, area.position.y + Frame.BAR_HEIGHT + 13), words,
		HORIZONTAL_ALIGNMENT_CENTER, wide - 20, 10, -1, Color(1, 1, 1, alpha))


## Long enough to be read, longer for more words; then it fades away.
func _card_alpha(words: String) -> float:
	if run.trials.notice_left > 0:
		return 0.0
	var stays := clampf(1.5 + words.length() * 0.055, 3.0, 5.5)
	var age := _clock - _shown
	return clampf(minf(age * 6.0, (stays - age) * 3.0), 0.0, 1.0)


func _line(at: Vector2, words: String, points: int, color: Color) -> void:
	var from := at - Vector2(150, 0)
	_words.draw_string_outline(FONT, from, words, HORIZONTAL_ALIGNMENT_CENTER, 300, points, 3, Color("0b0816"))
	_words.draw_string(FONT, from, words, HORIZONTAL_ALIGNMENT_CENTER, 300, points, color)
