extends Control
## The in-run HUD: the design's hero chip and pills with the pack's bars and banners.

const Edge := preload("res://game/edge.gd")
const Skins := preload("res://game/skins.gd")
const Mastery := preload("res://game/mastery.gd")
const Reactions := preload("res://game/reactions.gd")
signal pause_pressed

const Meta := preload("res://game/meta.gd")
const Frame := preload("res://ui/frame.gd")
const Hero := preload("res://game/hero.gd")
const ICONS := preload("res://assets/design/fd8bcbfd.png")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const LINE := Color("0b0816")
const PANEL := Color("231b40")
const EDGE := Color("4b3f82")
const GOLD := Color("ffe45e")
## Cells of the design's small icon sheet.
const COIN := 29
const ESSENCE := 59
const KEY := 26
const FLAG := 63
## With this many foes left, the ones out of sight get an arrow at the edge of the screen.
const FEW_FOES := 3

var run: Node
var _pause := Button.new()
var _toast := ""
var _toast_left := 0.0
var _banner := ""
var _banner_time := 0.0
var _combo_shown := 0
## Someone's words appear letter by letter, so many a second, with a small stop at a comma and a longer one at the end of a sentence.
const SAID_LETTERS := 36.0
const SAID_STOPS := {",": 0.09, ";": 0.12, ":": 0.12, ".": 0.2, "!": 0.2, "?": 0.24}
## After the last letter a line stays for a look at the face, and for what the eye still has to catch up with.
const SAID_LOOK := 1.8
const SAID_LEFT := 32.0
## Who has a voice for the letters, by the portrait: [sound, pitch]. The first that fits; the others appear in silence.
const VOICES: Array = [["por-boss-final-p4", "guardvoice", 0.82], ["por-boss-final-tired", "guardvoice", 0.72], ["por-boss-final-memory", "guardvoice", 1.18],
	["por-boss-final", "guardvoice", 1.0], ["por-myst-seraph", "seraphvoice", 1.0]]
## Lines still to be said: [portrait, name, words]; the first is on show.
var _talk: Array = []
var _talk_left := 0.0
## Letters of the first line that can be seen, and how long until the next.
var _talk_shown := 0
var _talk_wait := 0.0
var _talk_breaks: Array = []


func _ready() -> void:
	Edge.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause.flat = true
	_pause.focus_mode = Control.FOCUS_NONE
	for style: String in ["normal", "hover", "pressed", "focus"]:
		_pause.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_pause.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause.position = Vector2(-32, 6)
	_pause.size = Vector2(26, 26)
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause)


func toast(text: String) -> void:
	_toast = text
	_toast_left = 2.0


## Someone speaks, a line after a line, under the fight's own words. If the same one says the same
## beginning again and more, it goes on from where it was.
func say(lines: Array) -> void:
	var goes_on: bool = talking() and not lines.is_empty() and lines[0][1] == _talk[0][1] and String(lines[0][2]).begins_with(_talk[0][2])
	_talk = lines.duplicate()
	_open_line(_talk_shown if goes_on else 0)


## Whoever was speaking is cut off.
func hush() -> void:
	_talk.clear()


func _open_line(shown := 0) -> void:
	_talk_shown = shown
	_talk_wait = 0.0
	_talk_left = _reading()
	_talk_breaks.clear()


## How long the line stays once all of it is there.
func _reading() -> float:
	return SAID_LOOK + _talk[0][2].length() / SAID_LEFT if talking() else 0.0


## There are letters still to come.
func typing() -> bool:
	return talking() and _talk_shown < _talk[0][2].length()


## A tap in the middle of a line shows the whole of it. False if it was whole already.
func finish() -> bool:
	if not typing():
		return false
	_talk_shown = _talk[0][2].length()
	return true


## The letters come, and after the last one the time to read runs. True once the line has had its time.
func _tell(delta: float) -> bool:
	if not typing():
		_talk_left -= delta
		return _talk_left <= 0
	var words: String = _talk[0][2]
	_talk_wait -= delta
	var heard := false
	while _talk_wait <= 0 and _talk_shown < words.length():
		var letter := words[_talk_shown]
		_talk_shown += 1
		_talk_wait += 1.0 / SAID_LETTERS
		# A stop belongs after a sign that something follows, not inside of a number or a row of dots.
		if _talk_shown < words.length() and (words[_talk_shown] == " " or letter == "." and words[_talk_shown] == "."):
			_talk_wait += float(SAID_STOPS.get(letter, 0.0)) * (1.0 if words[_talk_shown] == " " else 0.6)
		heard = heard or letter not in " .,;:!?-'\""
	if heard:
		_voice_letter(_talk[0][0])
	return false


## Sound itself lets no more than some twelve of them through in a second.
func _voice_letter(face: String) -> void:
	for row: Array in VOICES:
		if face.begins_with(row[0]):
			Sound.play(row[1], row[2])
			return


func next_line() -> void:
	_talk.pop_front()
	_open_line()


func lines_left() -> int:
	return _talk.size()


func talking() -> bool:
	return not _talk.is_empty()


## One of the pack's banners: "ui-hud-clear" or "ui-hud-warning".
func banner(sprite: String) -> void:
	_banner = sprite
	_banner_time = 0.0


## A trial's words or a banner are up: nothing else speaks in the middle of the screen.
func busy() -> bool:
	return _banner != "" or run != null and run.trials.notice_left > 0


func _process(delta: float) -> void:
	_toast_left -= delta
	if talking() and _tell(delta):
		next_line()
	# A banner waits its turn behind the words of a trial.
	if not (run and run.trials.notice_left > 0):
		_banner_time += delta
	if _banner_time > 1.6:
		_banner = ""
	queue_redraw()


func _box(area: Rect2, face := PANEL, edge := EDGE) -> void:
	draw_rect(area.grow_individual(2, 0, 2, 0), LINE)
	draw_rect(area.grow_individual(0, 2, 0, 2), LINE)
	draw_rect(area, face)
	draw_rect(area.grow(-0.5), edge, false, 1)


func _words(at: Vector2, text: String, points: int, color := Color.WHITE) -> void:
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, LINE)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


func _width(text: String, points: int) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x


func _icon(at: Vector2, index: int, side := 12.0) -> void:
	draw_texture_rect_region(ICONS, Rect2(at, Vector2(side, side)), Rect2(index % 10 * 24, index / 10 * 24, 24, 24))


## A pill with an icon and a number; returns where the next one starts.
func _pill(at: Vector2, icon: int, text: String, color := Color.WHITE) -> float:
	var wide := 22 + _width(text, 10)
	_box(Rect2(at, Vector2(wide, 15)))
	_icon(at + Vector2(3, 1.5), icon)
	_words(at + Vector2(18, 11), text, 10, color)
	return at.x + wide + 7


## A bar of the pack: the full frame cut at the value, the rest taken from the empty one.
func _bar(at: Vector2, sprite: String, ratio: float, times := 2.0) -> void:
	var full := SpriteLibrary.frame(sprite, 0) as AtlasTexture
	var low := SpriteLibrary.frame(sprite, 2) as AtlasTexture
	var high := full.region.size.y
	var wide := full.region.size.x
	# The bar of a boss begins after its skull.
	var start := 10.0 if sprite == "ui-bar-boss2" else 2.0
	var cut := start + ceilf((wide - 2 - start) * clampf(ratio, 0, 1))
	if ratio <= 0.0:
		# Not a drop is left at its beginning either.
		cut = start - 1
	var part := func(from: AtlasTexture, left: float, take: float, x: float, shown: float) -> void:
		draw_texture_rect_region(from.atlas, Rect2(at + Vector2(x, 0) * times, Vector2(shown, high) * times),
			Rect2(from.region.position + Vector2(left, 0), Vector2(take, high)))
	part.call(full, 0.0, cut, 0.0, cut)
	if cut < wide - 2:
		part.call(low, wide - 8, 1.0, cut, wide - 2 - cut)
	part.call(low, wide - 2, 2.0, wide - 2, 2.0)


func _picture(sprite: String, at: Vector2, times := 1.0, frame := 0) -> void:
	var texture := SpriteLibrary.frame(sprite, frame)
	draw_texture_rect(texture, Rect2(at, texture.get_size() * times), false)


## A piece of the HUD the guard has broken: bursting, broken, or coming together again.
func _ruin(what: String, corner: Vector2, on: CanvasItem = self) -> void:
	var age: float = run.finale.hud_time
	var sprite := what + ("-restore" if run.finale.hud == "restored" else "-break" if age < 1.0 else "-broken")
	var frame := mini(int(age * 12.0), 11) if not sprite.ends_with("-broken") else int(age * 8.0) % 8
	on.draw_texture(SpriteLibrary.frame(sprite, frame), corner)


const RARITY := {"common": Color("d8d0f5"), "rare": Color("27d3f5"), "epic": Color("ff4fc0"), "legend": Color("ffe45e")}
const BETTER := Color("5cf07f")
const WORSE := Color("ff5c6c")


## Damage, rate, damage a second, energy a shot and reach of a weapon in this hero's hands.
func _numbers(hero: Node, id: String, level: int) -> Array:
	var row: Dictionary = Data.weapon(id)
	# Each smith upgrade adds 15% damage.
	var damage: float = row["damage"] * (1.0 + 0.15 * level)
	var rate: float = Hero.per_second(row)
	return [damage, rate, damage * row["pellets"] * rate, hero.price(id) * hero.energy_scale, float(row["reach"]), float(row["knock"])]


func _short(value: float) -> String:
	return str(roundi(value)) if value >= 10 else String.num(value, 1).trim_suffix(".0")


## Arrows to the last foes of a fight that are off the screen.
func _stragglers() -> void:
	if run._waves_left > 0 or run._enemies.is_empty() or run._enemies.size() > FEW_FOES:
		return
	var centre: Vector2 = run._camera.get_screen_center_position()
	# Kept clear of the hero's chip above and the buttons below.
	var inside := Rect2(Vector2.ZERO, size).grow_individual(-18, -44, -18, -44)
	for enemy in run._enemies:
		if enemy.seen:
			continue
		var at: Vector2 = (enemy.position - centre) * run._camera.zoom.x + size / 2
		var spot := _edge(at, inside)
		draw_set_transform(spot, (at - spot).angle())
		var texture := SpriteLibrary.frame("ui-offscreen-arrow", int(Time.get_ticks_msec() / 125) % 4)
		draw_texture_rect(texture, Rect2(Vector2(-12, -12), Vector2(24, 24)), false)
		draw_set_transform(Vector2.ZERO)


## Running challenges under the top edge, and the announcement of a new one.
func _goals() -> void:
	var y := 42.0 if run.boss() else 8.0
	for goal: Array in [run.trials.progress(), run.pact.progress()]:
		if goal.is_empty():
			continue
		var share: float = goal[1]
		# A bet counts up to its limit, a trial counts its time down.
		var near: bool = share >= 0 and (share > 0.75 if goal[0].begins_with("BET") else share < 0.3)
		var color := WORSE if near else Color("d9b8ff") if goal[0].begins_with("BET") else GOLD
		var wide := _width(goal[0], 8) + 14
		var area := Rect2((size.x - wide) / 2, y, wide, 17 if share >= 0 else 14)
		_box(area)
		_words(area.position + Vector2(7, 10), goal[0], 8, color)
		if share >= 0:
			draw_rect(Rect2(area.position + Vector2(7, 13), Vector2((wide - 14) * clampf(share, 0, 1), 2)), color)
		y += area.size.y + 5
	if run.trials.notice_left > 0:
		var notice: Array = run.trials.notice
		var fade := minf(1.0, run.trials.notice_left * 4.0)
		var wide := maxf(_width(notice[1], 10), _width(notice[3], 8)) + 28.0
		wide = clampf(wide, 210.0, 330.0)
		var area := Rect2(roundf((size.x - wide) / 2), 60, wide, 48 if notice[3] != "" else 36)
		Frame.draw(self, area, notice[0], notice[2], fade)
		var lines := [[notice[1], 10, Color.WHITE, 31], [notice[3], 8, Color("9a8cd6"), 43]]
		for line: Array in lines:
			if line[0] != "":
				_words(Vector2((size.x - _width(line[0], line[1])) / 2, area.position.y + line[3]), line[0], line[1], Color(line[2], fade))


## The element of a weapon as a coloured badge; a weapon without one shows nothing.
func _element_line(at: Vector2, row: Dictionary) -> void:
	var element := String(row["element"])
	if element == "":
		return
	var color: Color = Reactions.ELEMENT_COLORS[element]
	var name := element.to_upper()
	var badge := Rect2(at, Vector2(_width(name, 8) + 20, 13))
	draw_rect(badge, Color(color, 0.18))
	draw_rect(badge, color, false, 1.0)
	_picture("fx-mark-" + element, at + Vector2(3, 2.5))
	_words(at + Vector2(15, 10), name, 8, color)
	# What it does on its own; reactions belong to the handbook.
	var status := String(row["status"])
	var words := ""
	var own := Reactions.ELEMENT_WORDS.has(element) and not Reactions.reacts(element)
	if Reactions.STATUS_WORDS.has(status) and not own:
		words = "%s (%d%%)" % [Reactions.STATUS_WORDS[status], roundi(float(row["chance"]) * 100)]
	elif Reactions.ELEMENT_WORDS.has(element):
		words = Reactions.ELEMENT_WORDS[element]
	if words != "":
		_words(Vector2(badge.end.x + 6, at.y + 10), words, 7, Color.WHITE)


## The weapon on the floor, set against the one in the hands.
func _compare(hero: Node, id: String) -> void:
	var row: Dictionary = Data.weapon(id)
	var held: String = hero.weapons[hero.slot]
	var mine: Dictionary = Data.weapon(held)
	var new := _numbers(hero, id, 0)
	var old := _numbers(hero, held, hero.levels[hero.slot])
	# A legendary weapon needs one more line, for its trick.
	var perk: String = row["perk"]
	var more := 12.0 if perk != "" else 0.0
	var area := Rect2((size.x - 236) / 2, size.y - 96 - more, 236, 90 + more)
	_box(area)
	_words(area.position + Vector2(7, 12), String(row["name"]), 10, RARITY[row["rarity"]])
	var rarity := String(row["rarity"]).capitalize()
	_words(Vector2(area.end.x - 7 - _width(rarity, 8), area.position.y + 12), rarity, 8, RARITY[row["rarity"]])
	# How it attacks.
	_words(area.position + Vector2(7, 24), String(row["title"]), 8, GOLD)
	_words(area.position + Vector2(11 + _width(String(row["title"]), 8), 24), String(row["does"]), 7, Color("d8d0f5"))
	_element_line(area.position + Vector2(7, 28), row)
	var labels := ["DMG", "RATE", "DPS", "ENERGY", "RANGE", "PUSH"]
	for i in 6:
		var x := area.position.x + 7 + i * 38
		# For energy the smaller number wins.
		var gain: float = (old[i] - new[i]) if i == 3 else (new[i] - old[i])
		var color := Color.WHITE if absf(gain) < 0.05 else BETTER if gain > 0 else WORSE
		var value := _short(new[i])
		if i == 0 and row["pellets"] > 1:
			value += "x%d" % row["pellets"]
		_words(Vector2(x, area.position.y + 53), labels[i], 7, Color("9a8cd6"))
		_words(Vector2(x, area.position.y + 66), value, 11, color)
		var before := _short(old[i])
		if i == 0 and mine["pellets"] > 1:
			before += "x%d" % mine["pellets"]
		_words(Vector2(x, area.position.y + 77), before, 8, Color("8a80b8"))
	_words(area.position + Vector2(7, 87), "vs %s" % mine["name"], 7, Color("8a80b8"))
	var known := Mastery.progress(row["template"])
	if known != "":
		_words(Vector2(area.end.x - 7 - _width(known, 7), area.position.y + 87), known, 7,
			GOLD if Mastery.mastered(row["template"]) else Color("8a80b8"))
	if perk != "":
		_words(area.position + Vector2(7, 99), perk, 7, GOLD)


## What a thing on a counter does.
func _ware(near: Dictionary) -> void:
	var rarity: String = near["rarity"]
	var area := Rect2((size.x - 200) / 2, size.y - 60, 200, 48)
	_box(area)
	var slot := Rect2(area.position + Vector2(6, 6), Vector2(36, 36))
	draw_rect(slot, LINE)
	draw_rect(slot, RARITY[rarity], false, 1.0)
	_picture(near["id"], slot.position + Vector2(2, 2), 2.0)
	_words(area.position + Vector2(50, 18), near["name"], 11, RARITY[rarity])
	_words(area.position + Vector2(50, 34), near["text"], 9)


## Little boxes at the edge of the screen: something to open lies that way.
func _finds() -> void:
	if run.fighting() or busy() or talking():
		return
	var centre: Vector2 = run._camera.get_screen_center_position()
	var inside := Rect2(Vector2.ZERO, size).grow_individual(-20, -46, -20, -46)
	var taken: Array[Rect2] = []
	for node: AnimatedSprite2D in run.marked():
		var at: Vector2 = (node.position + Vector2(0, -8) - centre) * run._camera.zoom.x + size / 2
		if Rect2(Vector2.ZERO, size).grow(-6).has_point(at):
			continue
		var spot := _edge(at, inside)
		# Below the pause key and the map.
		if spot.x > size.x - 85 and spot.y < 122:
			spot.y = 122
		while taken.any(func(other: Rect2) -> bool: return other.has_point(spot)):
			spot.y += 26
		taken.append(Rect2(spot - Vector2(24, 24), Vector2(48, 48)))
		var way := (at - spot).normalized()
		var box := Rect2(spot - Vector2(11, 11), Vector2(22, 22))
		draw_rect(box.grow(1), LINE)
		draw_rect(box, GOLD)
		draw_rect(box.grow(-1), PANEL)
		var texture := node.sprite_frames.get_frame_texture(&"idle", 0) if node.sprite_frames.has_animation(&"idle") else null
		if texture:
			# The body alone, without the empty canvas round it.
			var part: Rect2 = (texture as HiTexture).placed.grow(-4) if texture is HiTexture else Rect2(Vector2.ZERO, texture.get_size())
			var fit := part.size * minf(18.0 / part.size.x, 18.0 / part.size.y)
			draw_texture_rect_region(texture, Rect2(spot - fit / 2, fit), part)
		var tip := spot + way * 21
		var side := way.orthogonal() * 5
		draw_colored_polygon(PackedVector2Array([tip + way * 2, tip - way * 7 + side * 1.4, tip - way * 7 - side * 1.4]), LINE)
		draw_colored_polygon(PackedVector2Array([tip, tip - way * 6 + side, tip - way * 6 - side]), GOLD)


## The nearest place at the edge of the screen that no button or chip covers.
func _edge(at: Vector2, inside: Rect2) -> Vector2:
	var spot := at.clamp(inside.position, inside.end)
	# Around the chip in the top corner and the keys in the bottom one.
	if spot.x < 165 and spot.y < 105:
		spot.y = 105
	elif spot.x > size.x - 135 and spot.y > size.y - 130:
		spot.y = size.y - 130
	return spot


func _draw() -> void:
	if not run:
		return
	if run.finale and (run.finale.hides_hud or run.finale.quiet):
		if talking():
			_draw_talk()
		return
	var hero: Node = run.hero()
	# Hero chip: portrait, health and energy.
	_box(Rect2(8, 7, 146, 36))
	draw_rect(Rect2(12, 10, 30, 30), LINE)
	_picture(Skins.face(Meta.data()["hero"]), Vector2(12, 10), 30.0 / SpriteLibrary.frame(Skins.face(Meta.data()["hero"])).get_width())
	if run.finale and run.finale.hud != "":
		_ruin("ui-hp", Vector2(47, 10) - Vector2(33, 17))
		_ruin("ui-mp", Vector2(47, 26) - Vector2(33, 17))
	else:
		_bar(Vector2(47, 10), "ui-bar-hp", hero.hp / hero.max_hp, 1.5)
		_bar(Vector2(47, 26), "ui-bar-mp", hero.energy / hero.max_energy, 1.5)
		_words(Vector2(128, 20), str(ceili(hero.hp)), 9)
		_words(Vector2(128, 36), str(int(hero.energy)), 9)
	if hero.hp < hero.max_hp * 0.3 and hero.hp > 0:
		_picture("fb-heartbeat", Vector2(158, 8), 1.0, int(Time.get_ticks_msec() / 125) % 8)
	# Floor, coins and keys.
	var x := 10.0
	# The training room has no floor, purse or way to pause: its own cross leads out.
	var training: bool = run.mode == "training"
	_pause.visible = not training
	if not training:
		var where := "W %d" % run.arena.wave() if run.mode == "arena" else "HEART" if run.stage == 3 else "%d-%d" % [run.floor_shown(), run.stage]
		x = _pill(Vector2(x, 47), FLAG, where)
		x = _pill(Vector2(x, 47), COIN, str(int(run.coins)), GOLD)
		x = _pill(Vector2(x, 47), ESSENCE, str(run.essence), Color("d9b8ff"))
		if run.keys > 0:
			_pill(Vector2(x, 47), KEY, str(run.keys))
	# The two weapons with what an attack costs; the one in the hands is framed in gold.
	for i in 2:
		var box := Rect2(10 + i * 33, 68, 28, 22)
		_box(box, PANEL, GOLD if i == hero.slot else EDGE)
		if hero.weapons[i] == "":
			continue
		var texture := SpriteLibrary.icon(hero.weapons[i])
		var side: Vector2 = texture.get_size() * minf(22.0 / texture.get_width(), 18.0 / texture.get_height())
		draw_texture_rect(texture, Rect2(box.get_center() - side / 2, side), false)
		var element := String(Data.weapon(hero.weapons[i])["element"])
		if element != "":
			draw_texture(SpriteLibrary.frame("fx-mark-" + element), box.end - Vector2(8, 8))
		# A slow weapon shows how long it still rests.
		var rate: float = float(Data.weapon(hero.weapons[i])["rate"]) * (1.0 + hero.rate_bonus)
		var wait: float = hero.wait_of(i)
		if rate < 0.6 and wait > 0.2:
			draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * clampf(wait * rate, 0.0, 1.0))), Color(0, 0, 0, 0.65))
			var seconds := str(ceili(wait))
			_words(Vector2(box.get_center().x - _width(seconds, 10) / 2, box.get_center().y + 4), seconds, 10)
		var cost: float = hero.price(hero.weapons[i]) * hero.energy_scale
		var text := String.num(cost, 1).trim_suffix(".0")
		_words(Vector2(box.get_center().x - _width(text, 9) / 2, box.end.y + 11), text, 9, Color("aef4ff") if hero.energy >= cost else Color("ff5c6c"))
	var near: Dictionary = run.inspected()
	if not near.is_empty():
		if Data.weapons.has(near["id"]):
			_compare(hero, near["id"])
		else:
			_ware(near)
	_stragglers()
	_finds()
	_goals()
	# Pause.
	if not _pause.visible:
		return
	var pause := Rect2(_pause.position, _pause.size)
	_box(pause, Color("34295f"))
	_icon(pause.position + Vector2(5, 5), 39, 16)
	var boss: Node = run.boss()
	if boss and not (run.finale and not run.finale.unveiled):
		var title: String = boss.title
		_words(Vector2((size.x - _width(title, 10)) / 2, 15), title, 10, Color("ffb8ec"))
		if not (run.finale and run.finale.bar_taken()):
			_bar(Vector2((size.x - 144) / 2, 18), "ui-bar-boss2", run.finale.bar_share() if run.finale else maxf(boss.hp, 0) / boss.max_hp)
	if run.combo >= 2:
		var text := "x%d COMBO" % run.combo
		var left: float = size.x - 58 - _width(text, 12)
		_words(Vector2(left, 22), text, 12, GOLD)
		# The time left to land the next kill, with a notch for the next reward.
		var area := Rect2(left, 26, _width(text, 12), 4)
		draw_rect(area.grow(1), LINE)
		draw_rect(Rect2(area.position, Vector2(area.size.x * clampf(run._combo_left / run.COMBO_TIME, 0.0, 1.0), 4)), GOLD)
		for i in run.COMBO_STEP:
			draw_rect(Rect2(left + i * area.size.x / run.COMBO_STEP, 32, area.size.x / run.COMBO_STEP - 1, 2),
				Color("aef4ff") if i < run.combo % run.COMBO_STEP else Color(LINE, 0.8))
	if _banner != "" and run.trials.notice_left <= 0:
		var index := mini(int(_banner_time * 10), 5) if _banner == "ui-hud-clear" else int(_banner_time * 6) % 4
		var texture := SpriteLibrary.frame(_banner, index)
		_picture(_banner, Vector2((size.x - texture.get_width() * 2) / 2, 58), 2.0, index)
	if talking():
		_draw_talk()
	# At a counter the ware and its price come first.
	if run.hints.line != "" and not run.inspected().has("price") and not busy() and not talking():
		var wide := _width(run.hints.line, 10) + 18
		# Low, clear of the hero and of what stands above; over the toast's place.
		var high: bool = not run.inspected().is_empty()
		var area := Rect2((size.x - wide) / 2, 66.0 if high else size.y - 64, wide, 17)
		if not high:
			area.position.x = _beside_dash(area)
		_box(area)
		draw_rect(Rect2(area.position, Vector2(3, area.size.y)), Color("27d3f5"))
		_words(area.position + Vector2(10, 12), run.hints.line, 10)
	if _toast_left > 0:
		var fade := minf(1.0, _toast_left * 2.5)
		var wide := _width(_toast, 11) + 18
		var low := 90 if talking() else 40
		var area := Rect2((size.x - wide) / 2, size.y - (low if run.inspected().is_empty() else 118), wide, 18)
		area.position.x = _beside_dash(area)
		draw_rect(area.grow(2), Color(LINE, fade))
		draw_rect(area, Color(PANEL, fade))
		draw_rect(Rect2(area.position, Vector2(3, area.size.y)), Color(GOLD, fade))
		draw_string(FONT, area.position + Vector2(10, 13), _toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, fade))


## The face, the name and the words of who is speaking.
func _draw_talk() -> void:
	var wide := 300.0
	var area := Rect2((size.x - wide) / 2, size.y - 68 if run.inspected().is_empty() else 66.0, wide, 46)
	if run.finale and not run.finale.words_low():
		# In his fight the words keep off the floor, where the hero has to be seen.
		area.position.y = 36.0
	area.position.x = _beside_dash(area)
	_draw_words(area)
	# A small arrow once a tap would turn the line.
	if run.can_hurry() and not typing():
		var tip := area.end - Vector2(9, 40 - (1.0 if fmod(_talk_left, 0.6) < 0.3 else 0.0))
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(6, 0), tip + Vector2(3, 4)]), GOLD)


func _draw_words(area: Rect2) -> void:
	var line: Array = _talk[0]
	if line[0] == "":
		_draw_thought(line[2])
		return
	_box(area)
	var face := SpriteLibrary.frame(line[0])
	_picture(line[0], area.position + Vector2(5, 5), 36.0 / face.get_width())
	_words(area.position + Vector2(47, 13), line[1], 10, GOLD)
	# The lines are broken as the whole will be: no word jumps down while it is being said.
	if _talk_breaks.is_empty():
		var whole := TextParagraph.new()
		whole.width = area.size.x - 54
		whole.add_string(line[2], FONT, 10)
		for i in mini(whole.get_line_count(), 2):
			_talk_breaks.append(whole.get_line_range(i))
	for i in _talk_breaks.size():
		var part: Vector2i = _talk_breaks[i]
		var seen := mini(part.y, _talk_shown) - part.x
		if seen > 0:
			draw_string(FONT, area.position + Vector2(47, 26 + i * FONT.get_height(10)), String(line[2]).substr(part.x, seen), HORIZONTAL_ALIGNMENT_LEFT, -1, 10)


## What is only thought has no face and no box: pale letters over the dark foot of the picture.
func _draw_thought(words: String) -> void:
	const POINTS := 14
	var y := size.y - 34.0
	for i in 5:
		draw_rect(Rect2(0, y - 26.0 + i * 5.0, size.x, size.y), Color(0.03, 0.02, 0.07, 0.2))
	var at := Vector2((size.x - _width(words, POINTS)) / 2.0, y)
	draw_string_outline(FONT, at, words.left(_talk_shown), HORIZONTAL_ALIGNMENT_LEFT, -1, POINTS, 5, LINE)
	draw_string(FONT, at, words.left(_talk_shown), HORIZONTAL_ALIGNMENT_LEFT, -1, POINTS, Color("ffe3f4"))


## Where a line of text at the foot starts so that it never lies over the dash button,
## wherever the player has put it.
func _beside_dash(area: Rect2) -> float:
	var dash: Vector2 = run._controls._button_center()
	var reach: float = run._controls.BUTTON_RADIUS * run._controls._grow("dodge")
	var button := Rect2(dash - Vector2(reach, reach), Vector2(reach, reach) * 2)
	if not area.grow(3).intersects(button):
		return area.position.x
	var left := button.position.x - 6 - area.size.x
	return left if left >= 6 else minf(button.end.x + 6, size.x - area.size.x - 6)
