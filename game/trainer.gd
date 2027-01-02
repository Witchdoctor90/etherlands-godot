extends CanvasLayer
## The trainer of debug builds: one panel that reaches into everything the game has.
## It opens from Settings, from the small button over a run or the hall, or with F1.

const Game := preload("res://game/game.gd")
const Edge := preload("res://game/edge.gd")
const Enemy := preload("res://game/enemy.gd")
const Meta := preload("res://game/meta.gd")
const Altar := preload("res://game/altar.gd")
const Talents := preload("res://game/talents.gd")
const Boons := preload("res://game/boons.gd")
const Unlocks := preload("res://game/unlocks.gd")
const Difficulty := preload("res://game/difficulty.gd")
const RunSave := preload("res://game/run_save.gd")

const TABS: Array[String] = ["Hero", "Weapons", "Items", "Foes", "Run", "Account", "World"]
const ROOMS: Array[String] = ["start", "fight", "mini", "boss", "chest", "merchant", "smith", "alchemist", "oracle", "captive", "mystic", "secret", "altar"]
const RARITIES: Array[String] = ["common", "rare", "epic", "legend"]

## The app that owns the screens and the run.
var app: Node
## Cheats that stay on, whatever run is going.
var god := false
var endless_energy := false
var no_cooldowns := false
var damage_times := 1.0
var speed_times := 1.0
var frozen := false
var foe_health := 1.0
var spawn_count := 1
var elite := ""

var _tab := "Hero"
var _rarity := "common"
var _foe_biome := "dungeon"
var _armed := ""
var _root := Control.new()
var _tabs := HBoxContainer.new()
var _body := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _status := Label.new()
var _open := Button.new()
var _said := ""
var _flow: HFlowContainer


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open.add_theme_font_size_override("font_size", 8)
	_open.focus_mode = Control.FOCUS_NONE
	_open.add_theme_color_override("font_color", Color("ffe45e"))
	_open.pressed.connect(open)
	add_child(_open)
	_root.visible = false
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var back := ColorRect.new()
	back.color = Color(0.05, 0.04, 0.09, 0.86)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(back)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	_root.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tabs)
	head.add_child(_button("CLOSE", close, Color("ff8a8a")))
	_status.add_theme_font_size_override("font_size", 8)
	_status.add_theme_color_override("font_color", Color("8ff0e0"))
	_status.clip_text = true
	column.add_child(_status)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	# A run waiting under a menu comes back, frozen, so that changes show at once.
	if app.run and not app.stack.is_empty() and app._result.is_empty():
		app.resume()
	_root.visible = true
	_hold(true)
	rebuild()


func close() -> void:
	_root.visible = false
	_armed = ""
	_hold(false)
	# A menu under the panel may show numbers that have just changed.
	if not app.stack.is_empty():
		app._show()


## Stops the run while the panel is up, without hiding it.
func _hold(on: bool) -> void:
	var run: Node = app.run
	if run and run.visible:
		run.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
		run._controls.release()
	if app.lobby:
		app.lobby.set_active(not on and app.stack.is_empty())


func _process(_delta: float) -> void:
	var in_settings: bool = app.current().begins_with("Settings")
	_open.visible = not is_open() and (in_settings or (app.stack.is_empty() and (app.run != null or app.lobby != null)))
	_open.text = "OPEN TRAINER" if in_settings else "TR"
	# Big enough for a thumb; in a run it sits left of the pause key, clear of the boss bar.
	_open.custom_minimum_size = Vector2(120, 22) if in_settings else Vector2(30, 22)
	_open.reset_size()
	var space := get_viewport().get_visible_rect().size
	_open.position = Vector2((space.x - _open.size.x) / 2, space.y - _open.size.y - 2) if in_settings else Vector2(space.x - _open.size.x - 40 - Edge.inset(get_viewport()), 4)
	var run: Node = app.run
	if not run:
		return
	var hero: Node = run.hero()
	run.cheat_frozen = frozen
	run.cheat_foe_health = foe_health
	hero.cheat_invincible = god
	hero.cheat_damage = damage_times
	hero.cheat_speed = speed_times
	if is_open() or god or frozen or endless_energy or no_cooldowns or [damage_times, speed_times, foe_health] != [1.0, 1.0, 1.0]:
		run.trained = true
	if endless_energy:
		hero.energy = hero.max_energy
	if no_cooldowns:
		hero.ability_wait = 0.0
		hero._cooldown = 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		if is_open():
			close()
		else:
			open()


# --- building the panel ---

func rebuild() -> void:
	var scrolled := _scroll.scroll_vertical
	for holder: Node in [_tabs, _body]:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	for tab in TABS:
		_tabs.add_child(_button(tab, _switch.bind(tab), Color("ffe45e") if tab == _tab else Color.WHITE))
	call("_tab_" + _tab.to_lower())
	_say_status()
	_scroll.set_deferred("scroll_vertical", scrolled)


func _switch(tab: String) -> void:
	_tab = tab
	_armed = ""
	_scroll.scroll_vertical = 0
	rebuild()


func _say_status() -> void:
	var text := _said
	var run: Node = app.run
	if run:
		var hero: Node = run.hero()
		text = "%d-%d %s | HP %d/%d EN %d/%d | coins %d ess %d | foes %d | %s" % [run.floor_number, run.stage, run.cells[run.at]["type"],
			hero.hp, hero.max_hp, hero.energy, hero.max_energy, run.coins, run.essence, run.enemies().size(), _said]
	else:
		text = "No run | essence %d gems %d | %s" % [SaveGame.data["essence"], Store.gems, _said]
	_status.text = text


func _button(text: String, action: Callable, color := Color.WHITE) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 22)
	button.add_theme_font_size_override("font_size", 8)
	button.add_theme_color_override("font_color", color)
	button.focus_mode = Control.FOCUS_NONE
	# Lets a finger drag the list from on top of a button.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(action)
	return button


func _section(title: String) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", Color("b48bff"))
	_body.add_child(label)
	_flow = HFlowContainer.new()
	_body.add_child(_flow)


## A button that does something and draws the panel anew.
func _add(text: String, action: Callable, icon := "", color := Color.WHITE) -> void:
	var button := _button(text, func() -> void:
		_said = text
		action.call()
		_after(), color)
	button.name = text.validate_node_name()
	if icon != "" and SpriteLibrary.has(icon):
		button.icon = SpriteLibrary.frame(icon)
		button.expand_icon = true
		button.custom_minimum_size = Vector2(22 if text == "" else 96, 24)
	_flow.add_child(button)


func _toggle(text: String, on: bool, action: Callable) -> void:
	_add(("[x] " if on else "[ ] ") + text, action, "", Color("7ddf64") if on else Color.WHITE)


## A button for what cannot be taken back: the first tap arms it, the second does it.
func _danger(text: String, action: Callable) -> void:
	var armed := _armed == text
	_flow.add_child(_button("TAP AGAIN: " + text if armed else text, func() -> void:
		if _armed == text:
			_armed = ""
			_said = text
			action.call()
			_after()
		else:
			_armed = text
			rebuild(), Color("ff6b6b")))


func _after() -> void:
	# The action itself has closed the panel and let the run go on: it must not be held again.
	if not is_open():
		return
	var run: Node = app.run
	# An end screen or a choice has taken over: the panel steps aside.
	if run and not app.stack.is_empty() and not app.current().begins_with("Settings"):
		_root.visible = false
		return
	if run and run.visible:
		run.process_mode = Node.PROCESS_MODE_DISABLED
		run._update_hud()
	rebuild()


## Actions that need a run are offered only during one.
func _need_run() -> bool:
	if app.run:
		return false
	_section("No run is going")
	_add("Start a run", func() -> void:
		app.start_run()
		_hold(true))
	return true


# --- hero ---

func _tab_hero() -> void:
	_section("Cheats (stay on between runs)")
	_toggle("God mode", god, func() -> void: god = not god)
	_toggle("Endless energy", endless_energy, func() -> void: endless_energy = not endless_energy)
	_toggle("No cooldowns", no_cooldowns, func() -> void: no_cooldowns = not no_cooldowns)
	for times in [1, 2, 10, 1000]:
		_toggle("Damage x%d" % times, damage_times == times, func() -> void: damage_times = times)
	for times in [1.0, 1.5, 2.0]:
		_toggle("Speed x%s" % str(times), speed_times == times, func() -> void: speed_times = times)
	_section("Play as")
	for id: String in Data.heroes:
		_add(Data.heroes[id]["name"], _play_as.bind(id), "hero-%s-idle" % id)
	if _need_run():
		return
	var hero: Node = app.run.hero()
	_section("Health and energy")
	_add("Full heal", func() -> void:
		hero.hp = hero.max_hp
		hero.energy = hero.max_energy)
	_add("HP = 1", func() -> void: hero.hp = 1.0)
	_add("HP half", func() -> void: hero.hp = hero.max_hp * 0.5)
	_add("Energy = 0", func() -> void: hero.energy = 0.0)
	for amount in [50, -50]:
		_add("Max HP %+d" % amount, func() -> void:
			hero.max_hp = maxf(hero.max_hp + amount, 1)
			hero.hp = minf(maxf(hero.hp + amount, 1), hero.max_hp))
		_add("Max energy %+d" % amount, func() -> void:
			hero.max_energy = maxf(hero.max_energy + amount, 0)
			hero.energy = minf(hero.energy, hero.max_energy))
	_section("Stats: armor %d, crit %d%%, lifesteal %d%%, power %.2f" % [hero.armor, hero.crit * 100, hero.lifesteal * 100, hero.power])
	_add("Armor +20", func() -> void: hero.armor += 20)
	_add("Crit +10%", func() -> void: hero.crit += 0.1)
	_add("Lifesteal +5%", func() -> void: hero.lifesteal += 0.05)
	_add("Power +25%", func() -> void: hero.power += 0.25)
	_add("Attack speed +25%", func() -> void: hero.rate_bonus += 0.25)
	_add("Magnet +50", func() -> void: hero.magnet += 50)
	_section("Life and death")
	_add("Kill the hero", _kill_hero)
	_add("Revive", func() -> void: app.run.revive())
	_add("Outfit: 8 kills in a row", func() -> void:
		app.run.combo = 8
		app.run._combo_left = 20.0)
	_add("Outfit: second form", func() -> void:
		app.run.turned = true
		hero.turn())
	_section("Powers of this run (%d taken)" % app.run.boons.size())
	for id: String in Boons.ALL:
		_add(Boons.ALL[id][0], func() -> void: Boons.apply(app.run, id), Boons.ALL[id][2],
			Color("7ddf64") if app.run.boons.has(id) else Color.WHITE)


func _play_as(id: String) -> void:
	SaveGame.data["hero"] = id
	SaveGame.save()
	if app.run:
		# The run of the old hero is dropped, not counted.
		RunSave.clear()
		app.start_run()
		_hold(true)
	elif app.lobby:
		app.open_lobby()
		_hold(true)


func _kill_hero() -> void:
	var hero: Node = app.run.hero()
	god = false
	hero.cheat_invincible = false
	hero.hp = 1.0
	hero.aegis = false
	hero._hurt_left = 0.0
	hero._shield_left = 0.0
	hero._dodge_left = -1.0
	hero._block_wait = 1.0
	hero.hurt(1000000.0)
	# The death is played out by the run itself.
	close()


# --- weapons ---

func _tab_weapons() -> void:
	if _need_run():
		return
	var run: Node = app.run
	var hero: Node = run.hero()
	_section("In hand: %s +%d" % [hero.weapon["name"], run.weapon_level])
	_add("Upgrade +1", func() -> void: run.weapon_level += 1)
	_add("Upgrade -1", func() -> void: run.weapon_level = maxi(run.weapon_level - 1, 0))
	_add("Switch hands", func() -> void: hero.switch_weapon())
	_section("Rarity")
	for rarity in RARITIES:
		_toggle(rarity, _rarity == rarity, func() -> void: _rarity = rarity)
	var list: Array = Data.weapons.keys().filter(func(id: String) -> bool: return Data.weapons[id]["rarity"] == _rarity)
	_section("Take into the hand (%d)" % list.size())
	for id: String in list:
		var row: Dictionary = Data.weapons[id]
		var element: String = row.get("element", "")
		_add(row["name"] + (" (%s)" % element if element != "" else ""), func() -> void: hero.equip(id), id)
	_section("Or lay on the floor")
	for id: String in list:
		_add("", func() -> void: run.loot.drop_weapon(id, hero.position + Vector2(randf_range(-40, 40), randf_range(-30, 30))), id)


# --- items ---

func _tab_items() -> void:
	if _need_run():
		return
	var run: Node = app.run
	var hero: Node = run.hero()
	var spot := func() -> Vector2: return hero.position + Vector2.from_angle(randf() * TAU) * 40.0
	var kinds: Array = []
	for id: String in Data.items:
		if not kinds.has(Data.items[id]["kind"]):
			kinds.append(Data.items[id]["kind"])
	for kind: String in kinds:
		_section("Drop: " + kind)
		for id: String in Data.items:
			if Data.items[id]["kind"] == kind:
				_add(Data.items[id]["name"], func() -> void: run.loot.drop(id, spot.call()), id)


# --- foes ---

func _tab_foes() -> void:
	if _need_run():
		return
	var run: Node = app.run
	_section("Foes in the room: %d" % run.enemies().size())
	_add("Kill all", _kill_all)
	_toggle("Freeze foes", frozen, func() -> void: frozen = not frozen)
	for times in [1.0, 0.1, 5.0, 20.0]:
		_toggle("Spawn HP x%s" % str(times), foe_health == times, func() -> void: foe_health = times)
	_section("How many at once")
	for count in [1, 3, 10]:
		_toggle("x%d" % count, spawn_count == count, func() -> void: spawn_count = count)
	_section("Elite")
	_toggle("none", elite == "", func() -> void: elite = "")
	for kind: String in Enemy.TRAITS:
		_toggle(kind, elite == kind, func() -> void: elite = kind)
	_section("Bosses")
	for id: String in Data.bosses:
		_add("%s [%s]" % [Data.bosses[id]["title"], Data.bosses[id]["biome"]], _spawn_boss.bind(id), Data.bosses[id]["idle"])
	_section("Biome of the foes below")
	for row: Dictionary in Data.biomes.values():
		_toggle(row["id"], _foe_biome == row["id"], func() -> void: _foe_biome = row["id"])
	_section("Spawn")
	for id: String in Data.enemies:
		if Data.enemies[id]["biome"] == _foe_biome:
			_add(id, _spawn.bind(id), id)


func _spawn(id: String) -> void:
	var run: Node = app.run
	var row: Dictionary = Data.floors[str(run.floor_number)]
	for i in spawn_count:
		var enemy := Enemy.new()
		enemy.setup(id, row["hp"] * Difficulty.health(run.difficulty), row["dmg"] * Difficulty.damage(run.difficulty))
		if elite != "":
			enemy.make_elite(elite)
		enemy.position = run._free_point(run._room.inner().grow(-12))
		run._add_enemy(enemy)


func _spawn_boss(id: String) -> void:
	var run: Node = app.run
	if run.finale:
		_said = "Not in the hall of the Heart: go to another room first"
		return
	if is_instance_valid(run._boss):
		run._boss.hp = 0.0
		run._remove_dead()
	run._spawn_boss(Data.bosses[id]["kind"], id)


func _kill_all() -> void:
	var run: Node = app.run
	# The guard is not killed but beaten, form by form: without him his own scenes have nobody in them.
	if run.finale:
		if not run.finale.guard.staged:
			run.finale.clear()
			run.finale.guard.hp = run.finale.guard.floor_hp
		return
	for enemy in run.enemies():
		enemy.hp = 0.0
	run._remove_dead()


# --- run ---

func _tab_run() -> void:
	if _need_run():
		return
	var run: Node = app.run
	var hero: Node = run.hero()
	_section("Wallet of the run")
	for amount in [100, 1000]:
		_add("Coins +%d" % amount, func() -> void: run.coins += amount)
	_add("Coins = 0", func() -> void: run.coins = 0.0)
	_add("Essence +500", func() -> void: run.essence += 500)
	_add("Keys +3", func() -> void: run.keys += 3)
	_add("Experience +1000", func() -> void: run.xp += 1000)
	_section("Go to floor")
	for floor_number in range(1, Game.FLOORS + 1):
		for stage in [1, 2]:
			_add("%d-%d" % [floor_number, stage], _jump.bind(floor_number, stage))
	_section("The guard of the Heart")
	_add("To him, with the gift", _to_guard.bind(true))
	_add("To him, as the first time (you burn)", _to_guard.bind(false))
	if run.finale and not run.finale.guard.staged:
		_add("His form is spent (next scene)", func() -> void:
			run.finale.guard.hp = run.finale.guard.floor_hp)
		_add("He goes, his limbs come", func() -> void: _turn_of_guard(func(guard: Node2D) -> void: guard.leave()))
		_add("He comes", func() -> void: _turn_of_guard(func(guard: Node2D) -> void: guard.come(run.hero())))
		_add("His chest is bare", func() -> void: _turn_of_guard(func(guard: Node2D) -> void: guard.bare()))
		for blow: String in run.finale.Guard.BLOWS[run.finale.guard.phase - 1]:
			_add("His blow: " + blow, func() -> void:
				run.finale.clear()
				run.finale.guard.halt()
				run.finale.guard._bag = [blow]
				run.finale.guard._rest = 0.8
				_root.visible = false
				app.resume())
	_section("Biome: " + String(run.biome["name"]))
	for row: Dictionary in Data.biomes.values():
		_add(row["name"], func() -> void:
			run.biome = row
			run._weather.sprite = row["weather"]
			run._enter(run.at, Vector2i.ZERO))
	_section("Go to a room of this floor")
	for cell: Vector2i in run.cells:
		_add("%s %d,%d" % [run.cells[cell]["type"], cell.x, cell.y], func() -> void: run._enter(cell, Vector2i.ZERO), "",
			Color("ffe45e") if cell == run.at else Color.WHITE)
	_section("Turn this room into")
	for type in ROOMS:
		_add(type, _remake.bind(type))
	_section("This room")
	_add("Clear it", func() -> void:
		run._waves_left = 0
		_kill_all()
		if run._room.locked and not run.finale:
			run._on_cleared(run.cells[run.at]))
	_add("Reward chest", func() -> void:
		if not run._reward:
			run.cells[run.at]["reward"] = run._fill_reward("boss")
			run._place_reward(run.cells[run.at]["reward"]["spot"]))
	_add("Portal", func() -> void:
		if not run._portal:
			run._add_portal())
	for kind in ["heal", "curse", "gamble"]:
		_add("Shrine: " + kind, func() -> void:
			if not run._shrine:
				run._add_shrine(kind))
	_add("Reveal the map", func() -> void:
		for cell: Vector2i in run.cells:
			run.cells[cell]["visited"] = true
		run._map.show_map(run.cells, run.at))
	_section("Open a screen")
	for screen: String in ["SmithRoom", "Oracle", "Captive", "Mystic", "Boon", "FloorChest"]:
		_add(screen, func() -> void:
			_root.visible = false
			run._controls.release()
			run.interact.emit(screen))
	_section("End the run")
	_add("Skip stage", func() -> void: run.skip_stage())
	_add("Win now", func() -> void:
		_root.visible = false
		run._done = true
		run._controls.release()
		run.finished.emit(true))
	_add("Lose now", _kill_hero)


## The run that floors can be changed in: the other modes have none.
func _plain_run() -> Node:
	if app.run.mode in ["training", "tutorial", "arena", "rush"]:
		app.start_run()
		_hold(true)
	return app.run


func _jump(floor_number: int, stage: int) -> void:
	var run: Node = _plain_run()
	run.loot.arms.clear()
	run.floor_number = floor_number
	run.stage = 1
	run._new_stage()
	if stage == 2:
		run.stage = 2
		run._new_stage()


func _turn_of_guard(what: Callable) -> void:
	app.run.finale.clear()
	app.run.finale.guard.halt()
	what.call(app.run.finale.guard)
	_root.visible = false
	app.resume()


func _to_guard(gift: bool) -> void:
	SaveGame.data["guard"] = {"met": true, "gift": true} if gift else {}
	var run: Node = _plain_run()
	run.floor_number = Game.FLOORS
	run.stage = 3
	run.loot.arms.clear()
	run._new_stage()
	_root.visible = false
	app.resume()


func _remake(type: String) -> void:
	var run: Node = app.run
	var info: Dictionary = run.cells[run.at]
	info["type"] = type
	info["cleared"] = false
	info["used"] = false
	info.erase("reward")
	info.erase("shrine")
	info["plan"] = "open"
	run._enter(run.at, Vector2i.ZERO)


# --- account ---

func _tab_account() -> void:
	_section("Currencies: essence %d, gems %d" % [SaveGame.data["essence"], Store.gems])
	for amount in [1000, 100000]:
		_add("Essence +%d" % amount, func() -> void: Meta.give("essence", amount))
	_add("Essence = 0", func() -> void:
		SaveGame.data["essence"] = 0
		SaveGame.save())
	for amount in [100, 1000]:
		_add("Gems +%d" % amount, func() -> void: Store.add(amount))
	_add("Keeper's Oath: " + ("sworn" if Store.oath else "not sworn"), func() -> void: Store.set_oath(not Store.oath))
	_add("Spend all gems", func() -> void: Store.spend(Store.gems))
	_section("Progress")
	_add("Good ending: " + ("seen" if SaveGame.data.get("good_ending", false) else "not seen"), func() -> void:
		SaveGame.data["good_ending"] = not SaveGame.data.get("good_ending", false)
		SaveGame.save())
	_add("Heroes: " + ("for sale" if Meta.heroes_open() else "shut until the first win"), func() -> void:
		SaveGame.data["cleared"] = -1 if Meta.heroes_open() else 0
		SaveGame.save())
	_add("Unlock all heroes", func() -> void:
		for id: String in Data.heroes:
			Meta.section("heroes")[id] = true
		SaveGame.save())
	_add("Max altar", func() -> void:
		var ranks := {}
		for id: String in Altar.NODES:
			ranks[id] = Altar.MAX_RANK
		SaveGame.data["altar"] = ranks
		SaveGame.save())
	_add("Max mastery and talents", func() -> void:
		for hero: String in Data.heroes:
			Meta.section("mastery")[hero] = Talents.MASTERY_COSTS.size()
			SaveGame.data["talents"][hero] = Data.talents.keys().filter(func(id: String) -> bool:
				return Data.talents[id]["hero"] in ["all", hero])
		SaveGame.save())
	_add("Forge all blueprints", func() -> void:
		for id: String in Data.weapons:
			Meta.section("blueprints")[id] = true
		SaveGame.save())
	_add("All blueprints (unforged)", func() -> void:
		for id: String in Data.weapons:
			if not Meta.section("blueprints").has(id):
				Meta.section("blueprints")[id] = false
		SaveGame.save())
	_add("Open every unlock step", func() -> void:
		for step: Array in Unlocks.STEPS:
			var stats := Meta.section("stats")
			stats[step[0]] = maxi(int(stats.get(step[0], 0)), int(step[1]))
			if step[0] == "wins":
				SaveGame.data["wins"] = maxi(SaveGame.data["wins"], int(step[1]))
		SaveGame.save())
	_add("Discover everything", func() -> void:
		for id: String in Data.weapons:
			Meta.discover("weapons", id)
		for id: String in Data.enemies:
			Meta.discover("enemies", id)
		SaveGame.save())
	_add("All difficulties", func() -> void:
		SaveGame.data["cleared"] = Difficulty.MAX - 1
		SaveGame.save())
	_add("Account XP +5000", func() -> void:
		SaveGame.data["xp"] += 5000
		SaveGame.save())
	_add("Season XP +1000", func() -> void: Meta.season_xp(1000))
	_add("New day (quests, deal, gift)", func() -> void:
		Meta.section("daily").clear()
		Meta.today_stats()
		SaveGame.save())
	_section("Difficulty of the next run: %d" % Difficulty.selected())
	for level in Difficulty.highest() + 1:
		_toggle(str(level), Difficulty.selected() == level, func() -> void: Difficulty.select(level))
	_section("Careful")
	_danger("Reset all progress", _reset)


## As after a fresh install, but for gems and purchases, and the settings of the device.
func _reset() -> void:
	RunSave.clear()
	var settings: Dictionary = SaveGame.data.get("settings", {})
	SaveGame.data = {"hero": "knight", "essence": 0, "altar": {}, "altar_on": {}, "variant": {}, "skins": {}, "records": {}, "weekly_won": 0, "weekly_best": {}, "mastery": {}, "heroes": {}, "runs": 0, "wins": 0, "best_floor": 0,
		"total_kills": 0, "xp": 0, "talents": {}, "settings": settings}
	SaveGame.save()
	_root.visible = false
	app.open_menu()


# --- world ---

func _tab_world() -> void:
	_section("Game speed")
	for pace in [0.1, 0.25, 0.5, 1.0, 2.0, 4.0]:
		_toggle("x%s" % str(pace), is_equal_approx(Engine.time_scale, pace), func() -> void: Engine.time_scale = pace)
	_section("Picture")
	for quality in 3:
		_toggle("Quality %d" % quality, int(Meta.setting("quality")) == quality, func() -> void: Meta.set_setting("quality", quality))
	_toggle("Collision shapes (from the next room)", get_tree().debug_collisions_hint, func() -> void:
		get_tree().debug_collisions_hint = not get_tree().debug_collisions_hint)
	_section("Info: %d fps, %d nodes, %.0f MB" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	_add("Refresh", func() -> void: pass)
	_section("Screens")
	_add("All screens", func() -> void:
		_root.visible = false
		app.open("DevIndex"))
