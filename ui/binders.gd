extends RefCounted
## Puts the game's data and actions into the design screens.

const Altar := preload("res://game/altar.gd")
const Variants := preload("res://game/variants.gd")
const Records := preload("res://game/records.gd")
const Weekly := preload("res://game/weekly.gd")
const Skins := preload("res://game/skins.gd")
const Journal := preload("res://game/journal.gd")
const Unlocks := preload("res://game/unlocks.gd")
const Meta := preload("res://game/meta.gd")
const Forge := preload("res://game/forge.gd")
const Difficulty := preload("res://game/difficulty.gd")
const Talents := preload("res://game/talents.gd")
const View := preload("res://ui/design_view.gd")
const Captives := preload("res://game/captives.gd")
const Services := preload("res://game/services.gd")
const Boons := preload("res://game/boons.gd")
const Curses := preload("res://game/curses.gd")

## Links of the design pages that are not screen ids.
const LINKS := {"Main": "@menu", "Hub": "@resume", "Loading": "Loading", "#": "", "GemStore": "GemStore"}
const COLOR_NAMES := {"common": "t1", "rare": "t3", "epic": "t4", "legend": "t5"}
const RARITY_SLOT := {"common": "r1", "rare": "r3", "epic": "r4", "legend": "r5"}
const SLOT_COLORS := {"r1": "rgb(109, 95, 174)", "r2": "rgb(92, 240, 127)", "r3": "rgb(39, 211, 245)", "r4": "rgb(255, 79, 192)", "r5": "rgb(255, 166, 46)", "curse": "rgb(255, 93, 108)"}
const TEXT_COLORS := {"t1": "rgb(216, 208, 245)", "t2": "rgb(92, 240, 127)", "t3": "rgb(39, 211, 245)", "t4": "rgb(255, 79, 192)", "t5": "rgb(255, 228, 94)",
	"dm": "rgb(154, 140, 214)", "gd": "rgb(255, 228, 94)", "gn": "rgb(92, 240, 127)", "rd": "rgb(255, 93, 108)", "cy": "rgb(174, 244, 255)", "mg": "rgb(255, 184, 236)", "wh": "rgb(255, 255, 255)"}
const ICON_NAMES := "sword axe bow staff shield dagger hammer gun bomb boots helm armor ring amulet book scroll potion flask heart bolt fire snow leaf skull star crown key lock chest coin gem map compass home bag gear volume mute play pause ff check cross info warn ask plus minus up down left right search trash trophy target clock eye hand rune dice bell mail flag unlock refresh poison shieldp speed"

var view: View
var app: Node
var run: Node


static func apply(id: String, to: View, owner: Node) -> void:
	var binder := new()
	binder.view = to
	binder.app = owner
	binder.run = owner.run
	binder._common()
	# Between runs coins do not exist: the same places show essence.
	if not binder.run or id.begins_with("Run") or id == "ReviveOffer":
		for icon: Dictionary in to.by_class("i-coin"):
			binder._set_icon(icon, "rune")
	if binder.has_method("_" + id):
		binder.call("_" + id)
	if owner.picked.erase("broke"):
		binder._refusal()


# --- helpers ----------------------------------------------------------------------

## "Not enough coins", over whatever room screen asked for them; gone at the next touch.
func _refusal() -> void:
	var box := _box(Rect2(318, 62, 212, 40), "rgb(52, 41, 95)")
	_box(Rect2(318, 62, 5, 40), "rgb(255, 92, 108)")
	_label(box["rect"].grow_individual(0, -12, 0, -12), "Not enough coins", 15, "rgb(232, 226, 255)")


## A price in essence on a button: the number alone does not say what it asks for.
func _priced(button: Dictionary) -> void:
	var area: Rect2 = button["rect"]
	# A button cut in half has room for a smaller sign only.
	var side := minf(24, area.size.y - 3)
	var icon := {"up": button, "cls": "ic s", "rect": Rect2(area.position + Vector2(10, (area.size.y - side) / 2), Vector2(side, side))}
	_set_icon(icon, "rune")
	# The tile is drawn at the sheet's own size: shrinking the node alone would cut the sign.
	var part := side / 24.0
	var at := ICON_NAMES.split(" ").find("rune")
	icon["tile"][1] = "-%.2fpx -%.2fpx" % [at % 10 * 24 * part, at / 10 * 24 * part]
	icon["tile"][2] = "%.2fpx %.2fpx" % [240 * part, 168 * part]
	if not button.has("kids"):
		button["kids"] = []
	button["kids"].append(icon)
	var label: Dictionary = button["t"][0]
	label["rect"] = Rect2(area.position + Vector2(24, 0), area.size - Vector2(24, 0))


func _common() -> void:
	# The design puts a pause key on room screens, where it only ever closes them: it shows a cross.
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == "Pause"):
		_icon_in(node, "cross")
		node["href"] = ""
		View.on(node, "@resume")
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.has("href")):
		var target: String = LINKS.get(node["href"], node["href"])
		if target != "":
			View.on(node, target)
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") in ["Back", "Close"]):
		View.on(node, "@back")
	# The wallet in the top bar.
	for pill: Dictionary in view.by_class("pill"):
		if view.by_class("plus", pill).is_empty():
			continue
		var gem := not view.by_class("i-gem", pill).is_empty()
		var held := _number(Store.gems if gem else int(Meta.data()["essence"]))
		view.set_text(pill, held)
		# Long sums take smaller digits: the plus beside them stays clear.
		for part: Dictionary in pill.get("t", []):
			part["px"] = minf(part["px"], 76.0 / maxf(held.length(), 4))
		View.on(pill, "GemStore" if gem else "Altar")


func _number(value: int) -> String:
	var text := str(value)
	for at in range(text.length() - 3, 0, -3):
		text = text.insert(at, " ")
	return text


func _text(old: String, value: String) -> Dictionary:
	return view.replace(old, value)


## Changes the colour of a node's words.
## A long name takes smaller letters rather than a second line over what is under it.
func _shrink(node: Dictionary, words: String, width: float) -> void:
	if words.length() <= 11:
		return
	for part: Dictionary in node.get("t", []):
		part["px"] = maxf(10.0, part["px"] * 11.0 / words.length())
		part["rect"] = Rect2(part["rect"].get_center().x - width / 2, part["rect"].position.y, width, part["rect"].size.y)


func _tint(node: Dictionary, name: String) -> void:
	for text: Dictionary in node.get("t", []):
		text["c"] = TEXT_COLORS[name]


func _set_icon(node: Dictionary, name: String) -> void:
	var small := "s" in String(node.get("cls", "")).split(" ")
	var cell := 24 if small else 36
	var at := ICON_NAMES.split(" ").find(name)
	node["tile"] = ["fd8bcbfd" if small else "b49c04ea", "-%dpx -%dpx" % [at % 10 * cell, at / 10 * cell], "240px 168px" if small else "360px 252px", "no-repeat"]


func _icon_in(node: Dictionary, name: String) -> void:
	var icons := view.by_class("ic", node)
	if not icons.is_empty():
		_set_icon(icons[0], name)


## Outline colour of a slot or panel.
func _outline(node: Dictionary, color: String) -> void:
	var sheet: String = node.get("sh", "")
	var first := sheet.substr(0, sheet.find(")") + 1)
	if first != "":
		node["sh"] = sheet.replace(first, color)


func _picture(slot: Dictionary, sprite: String) -> void:
	View.set_sprite(slot, sprite)


## A pack sprite instead of a design picture.
func _picture_at(sprite: String, rect: Rect2) -> void:
	_portrait(_box(rect, "rgba(0, 0, 0, 0)"), sprite)


func _portrait(node: Dictionary, sprite: String) -> void:
	node.erase("img")
	node["sprite"] = sprite


func _hero_art(node: Dictionary, hero: String) -> void:
	_portrait(node, Skins.strip(hero, "idle"))


func _face(node: Dictionary, hero: String) -> void:
	_portrait(node, Skins.face(hero))


func _images(of: Dictionary = view.tree) -> Array:
	return view.nodes(func(n: Dictionary) -> bool: return n.get("tag", "") == "img", of)


func _bars(of: Dictionary = view.tree) -> Array:
	return view.by_class("bar", of)


func _hero() -> String:
	return Meta.data()["hero"]


func _level() -> int:
	return SaveGame.level_for(int(Meta.data()["xp"]))


## HP, ATK, SPD and EN bars in the order the design shows them.
func _stats(hero: String, from: Dictionary = view.tree) -> void:
	var row: Dictionary = Data.heroes[hero]
	var weapon: Dictionary = Data.weapon(Meta.start_weapon(hero) if hero == _hero() else row["weapon"])
	var values := {"HP": [int(row["hp"]), 160.0], "ATK": [int(weapon["damage"]), 40.0], "SPD": [int(row["speed"] / 10.0), 12.0], "EN": [int(row["energy"]), 180.0]}
	for label: String in values:
		for node: Dictionary in view.by_text(label, from):
			var around: Array = node["up"]["kids"]
			var i := around.find(node)
			for next: Dictionary in around.slice(i + 1):
				if "bar" in String(next.get("cls", "")):
					view.set_bar(next, values[label][0] / values[label][1])
				elif next.has("t"):
					view.set_text(next, str(values[label][0]))
					break
			# Grid layouts keep label, bar and value in one row element.


func _resources() -> void:
	if not run:
		return
	var hero: Node = run.hero()
	var bars := _bars()
	if bars.size() >= 2:
		view.set_bar(bars[0], hero.hp / hero.max_hp)
		view.set_bar(bars[1], hero.energy / hero.max_energy)
	for pill: Dictionary in view.by_class("pill"):
		if view.text_of(pill) in ["128", "18", "38"]:
			view.set_text(pill, str(int(run.coins)))


# --- menu and heroes ---------------------------------------------------------------

func _Main() -> void:
	var images := _images()
	_face(images[0], _hero())
	_text("KNIGHT_07", String(Data.heroes[_hero()]["name"]).to_upper())
	_text("LV 12", "LV %d" % _level())
	var total := int(Meta.data()["xp"])
	var level := 1
	while total >= 250 * level:
		total -= 250 * level
		level += 1
	view.set_bar(_bars()[0], total / (250.0 * level))
	_hero_art(images[3], _hero())
	# The two beside the chosen hero are alive too.
	var others: Array = Data.heroes.keys().filter(func(h: String) -> bool: return h != _hero())
	_hero_art(images[1], others[0])
	_hero_art(images[2], others[1])
	_text("v1.0.0", "v" + String(ProjectSettings.get_setting("application/config/version")))
	# A run starts from the hall.
	var start: Dictionary = view.first("Start run")
	while not start.has("on") and not start["up"].is_empty():
		start = start["up"]
	view.set_text(view.first("Start run"), "Start")
	View.on(start, "@lobby")
	var waiting := Meta.todays_quests().filter(func(id: String) -> bool: return Meta.quest_claimable(id)).size() + int(Meta.login_ready())
	var counts := {"Daily quests": waiting, "Mail": Meta.unread(), "Achievements": Meta.unclaimed()}
	for label: String in ["Daily quests", "Achievements", "Mail"]:
		var button: Dictionary = view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == label)[0]
		var badges := view.by_class("bd", button)
		if badges.is_empty():
			if counts[label] == 0:
				continue
			var model: Dictionary = view.by_class("bd")[0]
			badges = [view.clone_into(model, button, button["rect"].end - Vector2(12, button["rect"].size.y + 12) - model["rect"].position)]
		view.set_text(badges[0], str(counts[label]))
		View.hide_node(badges[0], counts[label] == 0)
	if OS.is_debug_build():
		View.on(view.first("v" + String(ProjectSettings.get_setting("application/config/version"))), "DevIndex")


func _HeroSelect() -> void:
	var shown := _hero()
	var row: Dictionary = Data.heroes[shown]
	_hero_art(_images()[0], shown)
	var locked_model: Dictionary = view.by_class("i-lock")[0]
	var home: Rect2 = locked_model["up"]["rect"]
	for hero: String in Data.heroes:
		var name: String = Data.heroes[hero]["name"]
		var card: Dictionary = view.first(name.to_upper())["up"]
		_face(_images(card)[0], hero)
		if Meta.unlocked(hero):
			View.on(card, "@hero:" + hero)
			for lock: Dictionary in view.by_class("i-lock", card):
				View.hide_node(lock)
			_images(card)[0].erase("filter")
		else:
			View.on(card, "@locked:" + hero)
			_images(card)[0]["filter"] = "brightness(0.35)"
			if view.by_class("i-lock", card).is_empty():
				view.clone_into(locked_model, card, card["rect"].position - home.position)
				# The lock stands where an open hero shows its role.
				for role: Dictionary in view.by_text(_role(hero).capitalize(), card):
					View.hide_node(role)
		card["sh"] = view.first("KNIGHT")["up"]["sh"] if hero == shown else view.first("MAGE")["up"].get("sh", "")
	var titles := view.by_text("KNIGHT")
	view.set_text(titles[-1], String(row["name"]).to_upper())
	_text("TANK · LEVEL 12", "%s · LEVEL %d" % [_role(shown), _level()])
	_stats(shown)
	_text("Shield bash", Data.abilities[shown]["name"])
	_text("Stun nearby foes", String(Data.abilities[shown]["passive_text"]).get_slice(":", 0))
	View.on(view.first("Select")["up"] if view.first("Select").get("tag") != "a" else view.first("Select"), "Loadout")


func _role(hero: String) -> String:
	return {"knight": "TANK", "mage": "CASTER", "archer": "RANGED", "rogue": "ASSASSIN", "priest": "SUPPORT", "engineer": "GADGETS"}[hero]


func _HeroDetail() -> void:
	var hero := _hero()
	var row: Dictionary = Data.heroes[hero]
	var ability: Dictionary = Variants.ability(hero, Data.abilities[hero])
	_text("KNIGHT · TANK", "%s · %s" % [String(row["name"]).to_upper(), _role(hero)])
	_hero_art(_images()[0], hero)
	_text("LV 12", "LV %d" % _level())
	var total := int(Meta.data()["xp"])
	var level := _level()
	total -= 125 * level * (level - 1)
	_text("2 140 / 3 000 XP", "%s / %s XP" % [_number(total), _number(250 * level)])
	view.set_bar(_bars()[0], total / (250.0 * level))
	_stats(hero)
	_text("Passive · Iron will", "Passive · " + String(ability["passive_text"]).get_slice(":", 0))
	_text("Take 15% less damage below half HP.", String(ability["passive_text"]).get_slice(": ", 1))
	_text("Skill · Shield bash", "Skill · " + ability["name"])
	# The second form is told by what it does; the first one by its price.
	var line := "Cooldown %d s · costs %d energy." % [ability["cooldown"], ability["cost"]]
	var about := _text("Cooldown 8 s · costs 30 energy.", Variants.ALL[hero]["text"] if Variants.on(hero) else line)
	_variant_button(hero, about["up"])
	var weapon := Meta.start_weapon(hero)
	var name := _text("Iron blade", Data.weapons[weapon]["name"])
	_picture(view.by_class("slot", name["up"])[0], weapon)


## Under the skill: the switch between its two forms, or when the second one opens.
func _variant_button(hero: String, box: Dictionary) -> void:
	var other: String = Data.abilities[hero]["name"] if Variants.on(hero) else Variants.ALL[hero]["name"]
	var button: Dictionary = view.clone_into(view.first("Talents"), view.tree, Vector2.ZERO)
	var area := Rect2(box["rect"].position + Vector2(0, box["rect"].size.y + 5), Vector2(220, 22))
	button.erase("kids")
	button.erase("on")
	button.erase("op")
	button["rect"] = area
	var model: Array = view.nodes(func(n: Dictionary) -> bool: return n.has("t"), view.first("Talents"))
	var label: Dictionary = model[0]["t"][0].duplicate()
	label["rect"] = area
	label["align"] = 1
	label["px"] = 11
	button["t"] = [label]
	if Variants.open(hero):
		label["s"] = "Switch to %s" % other
		View.on(button, "@variant")
	else:
		label["s"] = "%s: mastery %d" % [other, Variants.OPENS_AT]
		button["op"] = 0.55


func _HeroLocked() -> void:
	var hero: String = app.picked.get("hero", "mage")
	var row: Dictionary = Data.heroes[hero]
	var price: int = Meta.HERO_PRICE[hero]
	var have := int(Meta.data()["essence"])
	_hero_art(_images()[0], hero)
	_text("ENGINEER · GADGETS", "%s · %s" % [String(row["name"]).to_upper(), _role(hero)])
	_text("Skill · Turret", "Skill · " + String(Data.abilities[hero]["name"]))
	_text("Auto-firing turret for 10 s.", String(Data.abilities[hero]["passive_text"]).get_slice(":", 0))
	_text("Reach player level 15 and pay the fee.", "Pay with essence from your runs.")
	_text("8 000", _number(price))
	_text("PLAYER LEVEL", "ESSENCE")
	_text("12 / 15", "%s / %s" % [_number(mini(have, price)), _number(price)])
	view.set_bar(_bars()[-1], have / float(price))
	_stats(hero)
	var button: Dictionary = view.first("Unlock")
	View.on(button, "@unlock" if have >= price else "NotEnoughCoins")
	if not Meta.heroes_open():
		_text("Pay with essence from your runs.", "Finish the dungeon as the Knight first.")
		_text("ESSENCE", "THE DUNGEON")
		_text("%s / %s" % [_number(mini(have, price)), _number(price)], "0 / 1")
		view.set_bar(_bars()[-1], 0.0)
		View.hide_node(button)


func _HeroUnlocked() -> void:
	var hero: String = app.picked.get("hero", "mage")
	_hero_art(_images()[0], hero)
	_text("ENGINEER", String(Data.heroes[hero]["name"]).to_upper())
	_text("Deploys auto-firing turrets.", String(Data.abilities[hero]["passive_text"]).get_slice(":", 0))
	View.on(view.first("View hero"), "@hero:" + hero)


## What has just joined the loot: the hero-unlocked card with the pack on it.
func _NewInPool() -> void:
	var steps: Array = app.picked.get("steps", [0])
	var weapons: Array = []
	var powers: Array = []
	for step: int in steps:
		if Unlocks.STEPS[step][2] == "":
			weapons.append_array(Unlocks.pack(step))
		else:
			powers.append(Services.Boons.ALL[Unlocks.STEPS[step][2]][0])
	var names: Array = weapons.map(func(id: String) -> String: return Data.weapons[id]["name"])
	var shown: String = Unlocks.STEPS[steps[0]][2]
	_portrait(_images()[0], weapons[0] if shown == "" else Services.Boons.ALL[shown][2])
	_text("ENGINEER", "NEW IN THE POOL")
	var line := ", ".join(powers.map(func(n: String) -> String: return "Power: " + n))
	if not names.is_empty():
		line = ("%s. " % line if line != "" else "") + ", ".join(names.slice(0, 2)) + (" +%d more" % (names.size() - 2) if names.size() > 2 else "")
	var said := _text("Deploys auto-firing turrets.", line)
	var dark := {"up": view.tree, "rect": Rect2(Vector2.ZERO, View.SIZE), "bg": "rgba(11, 8, 22, 0.62)"}
	view.tree["kids"].insert(1, dark)
	var button: Dictionary = view.first("View hero")
	view.set_text(button, "Great")
	View.on(button, "@back")
	View.hide_node(view.first("Later"))
	View.move(button, Vector2(422 - button["rect"].get_center().x, 26))
	_text("NEW HERO", "NEW LOOT")
	if names.size() <= 2:
		return
	View.on(said, "@newlist")
	_label(Rect2(212, said["rect"].end.y + 2, 420, 13), "Tap to see them all", 10, "rgb(154, 140, 214)")
	if not app.picked.get("newlist", false):
		return
	var panel := _box(Rect2(132, 60, 580, 270), "rgb(30, 24, 52)")
	panel["sh"] = "rgb(255, 166, 46) 0px 0px 0px 2px inset"
	View.on(panel, "@newlist")
	for i in mini(names.size(), 36):
		_label(Rect2(142 + (i % 3) * 190, 76 + (i / 3) * 20, 180, 16), names[i], 12, "rgb(216, 208, 245)")
	_label(Rect2(132, 312, 580, 14), "Tap to close", 10, "rgb(154, 140, 214)")


func _NotEnoughCoins() -> void:
	var hero: String = app.picked.get("hero", "mage")
	var price: int = Meta.HERO_PRICE[hero]
	var short := price - int(Meta.data()["essence"])
	_text("NOT ENOUGH COINS", "NOT ENOUGH ESSENCE")
	_text("Unlocking Engineer costs 8 000 coins.", "Unlocking %s costs %s." % [Data.heroes[hero]["name"], _number(price)])
	var line := view.first("You are 1 200 coins short. Earn them in runs or buy a pack.")
	view.set_text(line, "You are %s essence short. Clear more rooms." % _number(short))
	View.on(view.first("Close"), "@back")
	View.hide_node(view.first("Get coins"))
	var close: Dictionary = view.first("Close")
	var shift := Vector2(422 - close["rect"].get_center().x, 0)
	View.move(close, shift)


func _Loadout() -> void:
	var hero := _hero()
	_face(_images()[0], hero)
	view.set_text(view.first("KNIGHT"), String(Data.heroes[hero]["name"]).to_upper())
	_text("LV 12", "LV %d" % _level())
	_stats(hero)
	var slots := view.by_class("slot")
	var weapons := Meta.start_weapons(hero)
	var chosen := Meta.start_weapon(hero)
	var pages := ceili(weapons.size() / 4.0)
	var page: int = clampi(app.picked.get("arms", weapons.find(chosen) / 4), 0, pages - 1)
	if pages > 1:
		var more := _box(Rect2(slots[3]["rect"].end.x + 6, slots[3]["rect"].position.y, 38, slots[3]["rect"].size.y), "rgb(109, 95, 174)")
		_label(more["rect"], ">", 20, "rgb(255, 255, 255)")
		View.on(view.tree["kids"][-1], "@page:arms:%d" % ((page + 1) % pages))
		_label(Rect2(more["rect"].position + Vector2(0, more["rect"].size.y - 18), Vector2(38, 14)), "%d/%d" % [page + 1, pages], 11, "rgb(216, 208, 245)")
	weapons = weapons.slice(page * 4, page * 4 + 4)
	for i in 4:
		var slot: Dictionary = slots[i]
		slot.erase("op")
		if i >= weapons.size():
			slot["kids"] = []
			slot["op"] = 0.55
			_outline(slot, SLOT_COLORS["r1"])
			continue
		var weapon: String = weapons[i]
		_picture(slot, weapon)
		_outline(slot, SLOT_COLORS[RARITY_SLOT[Data.weapons[weapon]["rarity"]]])
		_select(slot, slots[0], weapon == chosen)
		View.on(slot, "@weapon_pick:" + weapon)
		if Meta.is_gift(hero, weapon):
			var tag := Rect2(slot["rect"].position + Vector2(5, slot["rect"].size.y - 17), Vector2(slot["rect"].size.x - 10, 13))
			var times := Meta.gifts().count(weapon)
			_box(tag, "rgb(255, 228, 94)")
			_label(tag, "%d RUN%s" % [times, "S" if times > 1 else ""], 11, "rgb(27, 19, 52)")
			View.on(view.tree["kids"][-1], "@weapon_pick:" + weapon)
	var carry := Meta.CARRY.keys()
	var pictures := {"potion": "ic-potion-hp", "energy": "ic-potion-en", "bomb": "", "scroll": ""}
	var held: String = Meta.data().get("carry", "potion")
	for i in 4:
		var slot: Dictionary = slots[4 + i]
		slot.erase("op")
		var sprite: String = pictures[carry[i]]
		if sprite != "" and SpriteLibrary.has(sprite):
			_picture(slot, sprite)
		_select(slot, slots[0], carry[i] == held)
		View.on(slot, "@carry:" + carry[i])
	var row := Data.weapon(chosen)
	var title := _text("IRON BLADE", String(row["name"]).to_upper())
	_tint(title, COLOR_NAMES[row["rarity"]])
	_text("COMMON · MELEE", "%s · %s" % [String(row["rarity"]).to_upper(), String(row["template"]).to_upper()])
	var words := view.first("Damage 12 · Speed fast")
	view.set_text(words, "Damage %d · %.1f/s · %s" % [int(row["damage"]), row["rate"], Meta.CARRY[held]])
	View.on(view.first("Start"), "Loading")
	_difficulty_panel()
	_mode_row()
	var plans := Meta.section("blueprints")
	var forge := _box(Rect2(490, 80, 112, 22), "rgb(109, 95, 174)")
	_label(forge["rect"], "FORGE  %d" % plans.size(), 12, "rgb(255, 228, 94)")
	View.on(view.tree["kids"][-1], "Forge")


## A box of its own between the weapon card and Start: the level and its newest rule.
func _difficulty_panel() -> void:
	var level := Difficulty.selected()
	_box(Rect2(630, 196, 196, 102), "rgb(36, 26, 66)")
	_label(Rect2(630, 202, 196, 16), "DIFFICULTY %d" % level, 16, "rgb(255, 228, 94)")
	for step: Array in [["<", 636, level - 1], [">", 788, level + 1]]:
		var open: bool = step[2] >= 0 and step[2] <= Difficulty.highest()
		var button := _box(Rect2(step[1], 222, 32, 30), "rgb(109, 95, 174)" if open else "rgb(54, 44, 92)")
		_label(button["rect"], step[0], 18, "rgb(255, 255, 255)")
		if open:
			View.on(button, "@difficulty:%d" % step[2])
	var note := "Win to unlock more" if level == Difficulty.highest() and level < Difficulty.MAX else "Rules add up"
	_label(Rect2(670, 228, 116, 18), "%d / %d" % [level, Difficulty.MAX], 14, "rgb(216, 208, 245)")
	_label(Rect2(630, 258, 196, 16), Difficulty.RULES[level], 12, "rgb(174, 244, 255)")
	_label(Rect2(630, 278, 196, 14), note, 11, "rgb(154, 140, 214)")


## Which kind of run Start begins.
func _mode_row() -> void:
	var chosen: String = Meta.data().get("mode", "")
	var x := 254.0
	for mode: Array in [["", "DUNGEON"], ["rush", "RUSH"], ["daily", "DAILY"], ["weekly", "WEEKLY"]]:
		var button := _box(Rect2(x, 298, 84, 34), "rgb(109, 95, 174)" if mode[0] == chosen else "rgb(54, 44, 92)")
		_label(button["rect"], mode[1], 14, "rgb(255, 228, 94)" if mode[0] == chosen else "rgb(216, 208, 245)")
		View.on(view.tree["kids"][-1], "@mode:" + String(mode[0]))
		x += 90.0
	var best: int = Meta.data().get("rush_time", 0)
	var note: String = {"": "Five floors, a boss at the end of each half", "rush": "Ten bosses in a row, nothing else",
		"daily": "Today's dungeon, the same for everyone",
		"weekly": Weekly.told(Weekly.week())}[chosen]
	if chosen == "rush" and best > 0:
		note = "Ten bosses in a row · best %02d:%02d" % [best / 60, best % 60]
	elif chosen == "daily":
		note += " · won today" if Meta.data().get("daily_won", "") == Meta.day() else " · first win +5 gems"
	if chosen in app.TIMED_MODES and not Meta.Clock.known():
		note = "Needs a connection: everyone plays the same one"
	_label(Rect2(250, 340, 366, 16), note, 11, "rgb(174, 244, 255)")
	if chosen == "weekly" and Meta.Clock.known():
		var week := Weekly.week()
		var tail := "won · best %s" % Records.clock(Weekly.best_time(week)) if Weekly.won(week) else "first win +%d essence, +%d gems" % [Weekly.ESSENCE, Weekly.GEMS]
		_label(Rect2(250, 356, 366, 14), "%d days left · %s" % [Weekly.days_left(), tail], 11, "rgb(255, 228, 94)")


## A plain panel added on top of a design screen.
func _box(rect: Rect2, color: String) -> Dictionary:
	var node := {"up": view.tree, "rect": rect, "bg": color}
	view.tree["kids"].append(node)
	return node


## One centred line of words added on top of a design screen.
func _label(rect: Rect2, words: String, px: int, color: String) -> Dictionary:
	var node := _box(rect, "rgba(0, 0, 0, 0)")
	node["t"] = [{"s": words, "f": "b", "px": px, "c": color, "rect": rect, "align": 1}]
	return node


var _plain_slot := ""


## The gold ring of the selected slot.
func _select(slot: Dictionary, model: Dictionary, selected: bool) -> void:
	if _plain_slot == "":
		_plain_slot = String(model.get("sh", "")).replace(", rgb(255, 228, 94) 0px 0px 0px 6px", "")
	var sheet := String(slot.get("sh", "")).replace(", rgb(255, 228, 94) 0px 0px 0px 6px", "")
	slot["sh"] = sheet + ", rgb(255, 228, 94) 0px 0px 0px 6px" if selected else sheet


func _Talents() -> void:
	var hero := _hero()
	_text("KNIGHT · TALENTS", "%s · TALENTS" % String(Data.heroes[hero]["name"]).to_upper())
	_text("7 pts", "%d pts" % Talents.points(hero))
	var branches := Talents.tree(hero)
	var design := {"defense": ["Vitality", "Plating", "Block", "Fortress"], "offense": ["Edge", "Rage", "Crit", "Warlord"]}
	var chosen: String = app.picked.get("talent", "")
	var cards := {}
	if chosen == "":
		for branch: String in design:
			for talent: Dictionary in branches[branch]:
				if chosen == "" and not Talents.learnt(hero).has(talent["id"]):
					chosen = talent["id"]
	for branch: String in design:
		for label: String in design[branch]:
			cards[label] = view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == label)[0]
	var icons := {"block": "shieldp", "energy": "rune", "speed": "boots", "lifesteal": "heart", "regen": "leaf", "cooldown": "clock"}
	for branch: String in design:
		var open := true
		for i in 4:
			var talent: Dictionary = branches[branch][i]
			var card: Dictionary = cards[design[branch][i]]
			var has: bool = Talents.learnt(hero).has(talent["id"])
			var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), card)
			view.set_text(texts[0], talent["name"])
			view.set_text(texts[1], "OWNED" if has else "%d pts" % talent["cost"])
			_tint(texts[1], "gn" if has else "gd")
			if i == 2 and branch == "defense":
				_icon_in(card, icons.get(talent["effect"], "shieldp"))
			var slot: Dictionary = view.by_class("slot", card)[0]
			slot.erase("op")
			if not has and not open:
				slot["op"] = 0.55
			_outline(slot, SLOT_COLORS["r3" if has else "r2" if open else "r1"])
			slot["sh"] = String(slot["sh"]).replace(", rgb(255, 228, 94) 0px 0px 0px 6px", "") + (", rgb(255, 228, 94) 0px 0px 0px 6px" if talent["id"] == chosen else "")
			View.on(card, "@pick_talent:" + talent["id"])
			if not has:
				open = false
	if chosen == "" or not Data.talents.has(chosen):
		chosen = branches["offense"][-1]["id"]
	app.picked["talent"] = chosen
	var talent: Dictionary = Data.talents[chosen]
	var title: Dictionary = view.by_text("Block")[-1]
	view.set_text(title, talent["name"])
	var about := view.first("Raise your shield to negate one hit every 6 s.")
	view.set_text(about, talent["text"])
	var button: Dictionary = view.first("Learn 2 pts")
	# The lower tree sits a little higher, so that the mastery button stays inside the panel.
	var panel: Dictionary = View.above(view.first("OFFENSE"), "pn")
	for kid: Dictionary in panel["kids"]:
		if kid["rect"].position.y >= 214:
			View.move(kid, Vector2(0, -10))
	_mastery_button(hero, button)
	if Talents.learnt(hero).has(chosen):
		view.set_text(button, "Owned")
		button.erase("on")
		button["op"] = 0.55
	else:
		view.set_text(button, "Learn %d pts" % talent["cost"])
		View.on(button, "UpgradeConfirm")
		if not _learnable(hero, chosen):
			button.erase("on")
			button["op"] = 0.55


## The button under the trees that buys the next rank of the hero's mastery.
func _mastery_button(hero: String, model: Dictionary) -> void:
	var button: Dictionary = view.clone_into(model, view.tree, Vector2.ZERO)
	button["rect"] = Rect2(30, 342, 580, 27)
	var label: Dictionary = button["t"][0]
	label["rect"] = button["rect"]
	label["align"] = 1
	var rank := Talents.mastery(hero)
	var price := Talents.mastery_price(hero)
	button.erase("op")
	button.erase("on")
	if price == 0:
		label["s"] = "Mastery 5/5"
		button["op"] = 0.55
		return
	label["s"] = "Mastery %d/5:  +%d points for %s essence" % [rank, Talents.MASTERY_POINTS[rank], _number(price)]
	if int(Meta.data()["essence"]) >= price:
		View.on(button, "@mastery")
	else:
		button["op"] = 0.55


func _learnable(hero: String, id: String) -> bool:
	for branch: Array in Talents.tree(hero).values():
		for row: Dictionary in branch:
			if not Talents.learnt(hero).has(row["id"]):
				if row["id"] == id and Talents.points(hero) >= int(row["cost"]):
					return true
				break
	return false


func _UpgradeConfirm() -> void:
	var talent: Dictionary = Data.talents[app.picked.get("talent", "vitality")]
	_text("LEARN BLOCK?", "LEARN %s?" % String(talent["name"]).to_upper())
	_text("Negate one hit every 6 seconds.", talent["text"] + ".")
	_text("Costs 2 talent points. You have 7.", "Costs %d talent points. You have %d." % [talent["cost"], Talents.points(_hero())])
	View.on(view.first("Cancel"), "@back")
	View.on(view.first("Learn"), "@talent:" + talent["id"])


func _LevelUp() -> void:
	_hero_art(_images()[0], _hero())
	_text("KNIGHT · LV 13", "%s · LV %d" % [String(Data.heroes[_hero()]["name"]).to_upper(), _level()])
	_text("+8", "+1%")
	view.set_text(view.by_text("+1")[0], "+1%")
	# Talent points come from a hero's mastery, not from levels.
	var third: Dictionary = view.first("TALENT")["up"]
	View.hide_node(third)
	# The two left stand in the middle; past level 11 there is no bonus left to show.
	for name: String in ["HP", "ATK"]:
		var box: Dictionary = view.first(name)["up"]
		View.move(box, Vector2(422 - 397 - box["rect"].size.x / 2 + 25, 0))
		View.hide_node(box, _level() > 11)
	View.on(view.first("Continue"), "@next")


func _Loading() -> void:
	view.play("ui-hud-spinner", Vector2(806, 354), 2.0, true)
	var tips := ["Roll through traps: a dodge makes you invulnerable for a moment.", "Levers and plates switch the traps of a room off.",
		"A key opens the richer lock of a chest.", "Break crates and barrels: they hide coins and food.", "Finish daily quests to climb the season pass."]
	var line := view.first("Roll through traps: a dodge makes you invulnerable for a moment.")
	view.set_text(line, tips[randi() % tips.size()])
	var bar: Dictionary = _bars()[0]
	var percent := view.first("62%")
	var step := func(value: float) -> void:
		view.set_bar(bar, value)
		view.set_text(percent, "%d%%" % int(value * 100))
		view.queue_redraw()
	step.call(0.0)
	var tween := view.create_tween()
	tween.tween_method(step, 0.0, 1.0, 0.8)
	tween.tween_callback(func() -> void: view.chosen.emit("@run"))


# --- progress ------------------------------------------------------------------------

## One row per entry, on the design's own cards; returns the cards in order.
func _cards(model_texts: Array) -> Array:
	return model_texts.map(func(value: String) -> Dictionary: return View.above(view.first(value), "pn"))


## Blueprints, on the cards of the achievements list: forge one, or take a forged weapon.
func _Forge() -> void:
	var cards := _cards(["First blood", "Monster hunter", "Explorer", "Treasure seeker", "Combo master", "Untouchable"])
	var plans := Forge.blueprints()
	var all: Array = plans.keys().filter(func(id: String) -> bool: return Data.weapons.has(id))
	all.sort_custom(func(a: String, b: String) -> bool: return int(plans[a]) > int(plans[b]))
	var page := _page("Forge", all.size(), cards.size(), Vector2(292, 17))
	_text("ACHIEVEMENTS", "FORGE")
	_label(Rect2(18, 370, 808, 15), "Bosses drop blueprints. Forge one with essence, then take it into your next run.", 11, "rgb(174, 244, 255)")
	View.hide_node(view.first("Profile"))
	# The wallet on the right says the rest.
	View.hide_node(view.first("7 / 48"))
	var model: Dictionary = view.first("Claim").duplicate()
	model.erase("up")
	var offset: Vector2 = model["rect"].position - cards[0]["rect"].position
	for i in cards.size():
		var card: Dictionary = cards[i]
		var index := page * cards.size() + i
		var empty := index >= all.size()
		var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), card)
		var keep := []
		for kid: Dictionary in card["kids"]:
			if kid["rect"].position.x < card["rect"].position.x + offset.x - 4:
				keep.append(kid)
		card["kids"] = keep
		View.hide_node(_bars(card)[0])
		View.hide_node(texts[2])
		var slot: Dictionary = view.by_class("slot", card)[0]
		slot.erase("op")
		if empty:
			view.set_text(texts[0], "Locked blueprint")
			view.set_text(texts[1], "Bosses drop them.")
			_picture(slot, "pr-anvil")
			card["op"] = 0.5
			_tint(texts[0], "dm")
			continue
		var id: String = all[index]
		var row: Dictionary = Data.weapon(id)
		view.set_text(texts[0], row["name"])
		_tint(texts[0], COLOR_NAMES[row["rarity"]])
		view.set_text(texts[1], "%s · %d dmg" % [String(row["rarity"]).capitalize(), int(row["damage"])])
		_picture(slot, id)
		var button: Dictionary = model.duplicate()
		button["up"] = card
		button["rect"] = Rect2(card["rect"].position + offset, model["rect"].size)
		var label: Dictionary = model["t"][0].duplicate()
		label["rect"] = button["rect"]
		label["align"] = 1
		if not plans[id]:
			label["s"] = _number(Forge.FORGE_PRICE[row["rarity"]])
			View.on(button, "@forge:" + id)
			if SaveGame.data["essence"] < Forge.FORGE_PRICE[row["rarity"]]:
				button["op"] = 0.55
		elif Meta.start_weapon(_hero()) == id:
			label["s"] = "Picked"
			button["op"] = 0.55
		else:
			label["s"] = "Take"
			View.on(button, "@weapon_pick:" + id)
		button["t"] = [label]
		button.erase("kids")
		card["kids"].append(button)
		if not plans[id]:
			_priced(button)


## The altar's nodes, on the cards of the achievements list; the bar is the rank.
func _Altar() -> void:
	var cards := _cards(["First blood", "Monster hunter", "Explorer", "Treasure seeker", "Combo master", "Untouchable"])
	var all: Array = Altar.NODES.keys() + [Altar.DEEP]
	var page := _page("Altar", all.size(), cards.size(), Vector2(292, 17))
	_text("ACHIEVEMENTS", "ALTAR")
	# Said once, above the cards: what a pair means.
	var note: Dictionary = view.clone(view.first("ALTAR"), Vector2(0, 24))
	note["t"][0]["px"] = 10
	note["t"][0]["f"] = "b"
	note["rect"].size.x = 320.0
	note["t"][0]["rect"] = Rect2(note["t"][0]["rect"].position, Vector2(320, 12))
	view.set_text(note, "Side by side: one works, switching is free")
	View.hide_node(view.first("Profile"))
	View.hide_node(view.first("7 / 48"))
	var model: Dictionary = view.first("Claim").duplicate()
	model.erase("up")
	var offset: Vector2 = model["rect"].position - cards[0]["rect"].position
	for i in cards.size():
		var card: Dictionary = cards[i]
		var index := page * cards.size() + i
		View.hide_node(card, index >= all.size())
		if index >= all.size():
			continue
		var id: String = all[index]
		var row: Array = Altar.row(id)
		var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), card)
		var keep := []
		for kid: Dictionary in card["kids"]:
			if kid["rect"].position.x < card["rect"].position.x + offset.x - 4:
				keep.append(kid)
		card["kids"] = keep
		view.set_text(texts[0], row[0])
		view.set_text(texts[1], row[1])
		# The achievement cards are drawn with tracks of different lengths.
		var track: Dictionary = _bars(card)[0]
		track["rect"] = Rect2(track["rect"].position, Vector2(_bars(cards[0])[0]["rect"].size.x, track["rect"].size.y))
		view.set_bar(track, Altar.rank(id) / float(Altar.MAX_RANK))
		view.set_text(texts[2], "%d/%d" % [Altar.rank(id), Altar.MAX_RANK])
		if id == Altar.DEEP:
			# No end to fill up to: the bar shows the way to the next ten.
			view.set_bar(track, Altar.rank(id) % 10 / 10.0)
			view.set_text(texts[2], str(Altar.rank(id)))
			if not Altar.full():
				view.set_text(texts[1], "Opens when the altar is full")
		var slot: Dictionary = view.by_class("slot", card)[0]
		slot.erase("op")
		_icon_in(slot, row[3])
		var button: Dictionary = model.duplicate()
		button["up"] = card
		button["rect"] = Rect2(card["rect"].position + offset, model["rect"].size)
		var label: Dictionary = model["t"][0].duplicate()
		label["rect"] = button["rect"]
		label["align"] = 1
		var price := Altar.price(id)
		if price == 0:
			label["s"] = "Locked" if id == Altar.DEEP else "Max"
			button["op"] = 0.55
		else:
			label["s"] = _number(price)
			if int(Meta.data()["essence"]) >= price:
				View.on(button, "@altar:" + id)
			else:
				button["op"] = 0.55
		button["t"] = [label]
		button.erase("kids")
		card["kids"].append(button)
		if Altar.rank(id) > 0 and Altar.partner(id) != "":
			# Two halves where one button stood: the price above, the switch below.
			var half: float = (button["rect"].size.y - 2.0) / 2.0
			button["rect"].size.y = half
			label["rect"] = button["rect"]
			var use: Dictionary = button.duplicate()
			use["rect"] = Rect2(button["rect"].position + Vector2(0, half + 2.0), button["rect"].size)
			var says: Dictionary = label.duplicate()
			says["rect"] = use["rect"]
			use.erase("on")
			use.erase("op")
			if Altar.active(id):
				says["s"] = "In use"
				use["op"] = 0.55
			else:
				says["s"] = "Use"
				View.on(use, "@altar_use:" + id)
				track["op"] = 0.35
			use["t"] = [says]
			use.erase("kids")
			card["kids"].append(use)
		if price != 0:
			_priced(button)


func _Achievements() -> void:
	var cards := _cards(["First blood", "Monster hunter", "Explorer", "Treasure seeker", "Combo master", "Untouchable"])
	var all: Array = Meta.achievements.keys()
	# Rewards waiting first, then what is closest to done, claimed ones last.
	var rank := func(id: String) -> float:
		if Meta.claimed(id):
			return 3.0
		if Meta.done(id):
			return 0.0
		return 2.0 - Meta.value_of(Meta.achievements[id]["stat"]) / float(Meta.achievements[id]["goal"])
	all.sort_custom(func(a: String, b: String) -> bool: return rank.call(a) < rank.call(b))
	var page := _page("Achievements", all.size(), cards.size(), Vector2(292, 17))
	_text("7 / 48", "%d / %d" % [all.filter(func(id: String) -> bool: return Meta.done(id)).size(), all.size()])
	var claim_model: Dictionary = view.first("Claim").duplicate()
	claim_model.erase("up")
	var reward_places := []
	for i in cards.size():
		var card: Dictionary = cards[i]
		var index := page * cards.size() + i
		View.hide_node(card, index >= all.size())
		if index >= all.size():
			continue
		var id: String = all[index]
		var row: Dictionary = Meta.achievements[id]
		var goal := int(row["goal"])
		var value := mini(Meta.value_of(row["stat"]), goal)
		var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), card)
		view.set_text(texts[0], row["name"])
		_tint(texts[0], row["color"])
		view.set_text(texts[1], row["text"])
		# Tracks of one length, and the count beside it however long it is.
		var bar: Dictionary = _bars(card)[0]
		bar["rect"] = Rect2(bar["rect"].position, Vector2(128, bar["rect"].size.y))
		view.set_bar(bar, value / float(goal))
		view.set_text(texts[2], "%d-%d" % [value / 10, value % 10] if row["stat"] == "best_floor" else "%d/%d" % [value, goal])
		var count: Dictionary = texts[2]["t"][0]
		count["rect"] = Rect2(Vector2(bar["rect"].position.x + 136, count["rect"].position.y), Vector2(70, count["rect"].size.y))
		var slot: Dictionary = view.by_class("slot", card)[0]
		slot.erase("op")
		_picture(slot, row["badge"])
		_outline(slot, SLOT_COLORS["r3" if Meta.done(id) else "r1"])
		reward_places.append([card, id, row])
	# The right end of a card: claim button, the reward, or "Done".
	var button_at: Vector2 = view.first("Claim")["rect"].position - cards[0]["rect"].position
	var button_size: Vector2 = view.first("Claim")["rect"].size
	for entry: Array in reward_places:
		var card: Dictionary = entry[0]
		var id: String = entry[1]
		var row: Dictionary = entry[2]
		var keep := []
		for kid: Dictionary in card["kids"]:
			if kid["rect"].position.x < card["rect"].position.x + button_at.x - 4:
				keep.append(kid)
		card["kids"] = keep
		var right := {"up": card, "rect": Rect2(card["rect"].position + button_at, button_size), "r": [], "cls": ""}
		var label := claim_model["t"][0].duplicate() as Dictionary
		label["rect"] = right["rect"]
		label["align"] = 1
		if Meta.claimed(id):
			label["s"] = "Done"
			label["c"] = TEXT_COLORS["gn"]
		elif Meta.done(id):
			right.merge(claim_model, false)
			right["up"] = card
			label["s"] = "Claim"
			View.on(right, "@claim:" + id)
		else:
			label["s"] = "%d %s" % [row["amount"], row["reward"]]
			label["c"] = TEXT_COLORS["wh"]
		right["t"] = [label]
		card["kids"].append(right)


## Current page of a long list, with the arrows that turn it (added to the header).
func _page(key: String, count: int, per_page: int, app_arrow := Vector2(326, 8)) -> int:
	var pages := maxi(1, ceili(count / float(per_page)))
	var page: int = clampi(app.picked.get(key, 0), 0, pages - 1)
	app.picked[key] = page
	if pages == 1:
		return 0
	var back: Dictionary = view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == "Back")[0]
	for i in 2:
		var arrow: Dictionary = view.clone(back, Vector2(400 + i * 60, 0) - Vector2(0, 0))
		arrow.erase("label")
		arrow.erase("href")
		arrow["cls"] = "arrow"
		View.move(arrow, app_arrow + Vector2(i * 48, 0) - arrow["rect"].position)
		arrow["rect"] = Rect2(arrow["rect"].position, Vector2(38, 38))
		# The icon shrinks with the box and stays in its middle.
		var icon: Dictionary = view.by_class("ic", arrow)[0]
		icon["cls"] = "ic s"
		icon["rect"] = Rect2(arrow["rect"].position + Vector2(7, 7), Vector2(24, 24))
		_set_icon(icon, "left" if i == 0 else "right")
		View.on(arrow, "@page:%s:%d" % [key, posmod(page + (1 if i == 1 else -1), pages)])
	return page


func _AchievementToast() -> void:
	view.play("fb-bell", Vector2(590, 50), 2.0, true)
	var id: String = app.picked.get("toast", "first_blood")
	_text("First blood", Meta.achievements[id]["name"])
	_text("+5", "+%d" % Meta.achievements[id]["amount"])
	if Meta.achievements[id]["reward"] == "essence":
		for icon: Dictionary in view.by_class("i-gem"):
			_set_icon(icon, "rune")
	View.on(view.tree, "@back")
	_picture(view.by_class("slot")[0], Meta.achievements[id]["badge"])
	_hero_art(_images()[0], _hero())


func _Profile() -> void:
	_face(_images()[0], _hero())
	view.set_text(view.first("KNIGHT"), String(Data.heroes[_hero()]["name"]).to_upper())
	_text("LV 12", "LV %d" % _level())
	var best := int(Meta.data()["best_floor"])
	var values := {"42": str(Meta.data()["runs"]), "5-1": "%d-%d" % [best / 10, best % 10] if best > 0 else "-",
		"9": str(Meta.data()["wins"]), "31h": "%dh" % (Meta.value_of("playtime") / 3600) if Meta.value_of("playtime") >= 3600 else "%dm" % (Meta.value_of("playtime") / 60),
		"6 120": _number(Meta.value_of("kills")), "27": str(Meta.value_of("bosses")), "84 300": _number(Meta.value_of("coins_earned")),
		"x42": "x%d" % Meta.value_of("best_combo")}
	var nodes := {}
	for old: String in values:
		nodes[old] = view.first(old)
	for old: String in values:
		view.set_text(nodes[old], values[old])
	# The design's bar picture under the level becomes the real experience bar.
	var bar: Dictionary = _images()[1]
	var level := _level()
	var total := int(Meta.data()["xp"]) - 125 * level * (level - 1)
	bar.erase("img")
	bar["bg"] = "rgb(11, 8, 22)"
	bar["kids"] = [{"up": bar, "rect": Rect2(bar["rect"].position + Vector2(3, 8), Vector2((bar["rect"].size.x - 6) * total / (250.0 * level), 8)), "bg": "rgb(92, 240, 127)", "cls": ""}]
	View.hide_node(view.first("Edit name"))
	var badges := view.by_class("slot")
	var earned: Array = Meta.achievements.keys().filter(func(id: String) -> bool: return Meta.done(id))
	var locked: Array = Meta.achievements.keys().filter(func(id: String) -> bool: return not Meta.done(id))
	var near := func(id: String) -> float: return Meta.value_of(Meta.achievements[id]["stat"]) / float(Meta.achievements[id]["goal"])
	locked.sort_custom(func(a: String, b: String) -> bool: return near.call(a) > near.call(b))
	var shown: Array = earned.slice(maxi(0, earned.size() - badges.size()))
	shown.append_array(locked)
	var panel: Dictionary = View.above(view.first("BADGES"), "pn")
	panel["rect"] = Rect2(panel["rect"].position, Vector2(panel["rect"].size.x, 150))
	var step: float = (panel["rect"].size.x - 20) / badges.size()
	for i in badges.size():
		var badge: Dictionary = badges[i]
		View.hide_node(badge, i >= shown.size())
		if i >= shown.size():
			continue
		var id: String = shown[i]
		var middle: float = panel["rect"].position.x + 10 + step * (i + 0.5)
		View.move(badge, Vector2(middle - badge["rect"].get_center().x, -6))
		_picture(badge, Meta.achievements[id]["badge"])
		if not id in earned:
			badge["op"] = 0.4
			_outline(badge, SLOT_COLORS["r1"])
		View.on(badge, "Achievements")
		var lines := _halves(Meta.achievements[id]["text"])
		for l in lines.size():
			_label(Rect2(middle - step / 2, badge["rect"].end.y + 8 + l * 13, step, 13), lines[l], 10,
				"rgb(92, 240, 127)" if id in earned else "rgb(154, 140, 214)")


## A short sentence cut into two lines of about one length.
func _halves(words: String) -> Array:
	var parts := words.split(" ")
	var first := ""
	var i := 0
	while i < parts.size() and first.length() + parts[i].length() / 2 < words.length() / 2:
		first += ("" if first == "" else " ") + parts[i]
		i += 1
	return [first, " ".join(parts.slice(i))]


## The best of every hero, kept on this device. Online tables wait for the server.
func _Leaderboard() -> void:
	var title: Dictionary = view.first("LEADERBOARD")
	view.set_text(title, "RECORDS")
	# Only the head of the design stays: the back button and the title.
	for node: Dictionary in view.tree["kids"]:
		if node["rect"].position.y > 70:
			View.hide_node(node)
	for chip: String in ["Daily", "Weekly", "All time"]:
		View.hide_node(view.first(chip))
	var heads := [["HERO", 120.0], ["BEST TIME", 250.0], ["LEVEL", 350.0], ["DEEPEST", 430.0], ["COMBO", 520.0], ["WINS", 610.0], ["RUNS", 690.0]]
	for head: Array in heads:
		_label(Rect2(head[1] - 45, 70, 90, 14), head[0], 11, "rgb(154, 140, 214)")
	var y := 88.0
	for hero: String in Data.heroes:
		var row := Records.of(hero)
		var mine: bool = hero == _hero()
		_box(Rect2(60, y, 690, 34), "rgb(54, 44, 92)" if mine else "rgb(30, 24, 52)")
		var level := int(row.get("level", -1))
		var cells := [String(Data.heroes[hero]["name"]), Records.clock(int(row.get("time", 0))), str(level) if level >= 0 else "-",
			Records.floor_name(int(row.get("depth", 0))), "x%d" % row["combo"] if row.get("combo", 0) else "-", str(int(row.get("wins", 0))), str(int(row.get("runs", 0)))]
		for i in heads.size():
			_label(Rect2(heads[i][1] - 45, y + 9, 90, 16), cells[i], 13, "rgb(255, 228, 94)" if i == 0 else "rgb(216, 208, 245)")
		y += 38.0


const RANK_COLORS := {"epic": "rgb(255, 79, 192)", "legendary": "rgb(255, 196, 46)", "mythic": "rgb(255, 93, 108)"}
const RANK_BACKS := {"epic": "rgb(52, 26, 66)", "legendary": "rgb(66, 46, 22)", "mythic": "rgb(72, 22, 36)"}
const OPEN := "rgb(54, 44, 92)"
const SHUT := "rgb(30, 24, 52)"


## The outfits of every hero, tried on before they are paid for; the colours lie on the second leaf.
func _Wardrobe() -> void:
	view.set_text(view.first("LEADERBOARD"), "WARDROBE")
	for node: Dictionary in view.tree["kids"]:
		if node["rect"].position.y > 70:
			View.hide_node(node)
	for chip: String in ["Daily", "Weekly", "All time"]:
		View.hide_node(view.first(chip))
	var leaf: String = app.picked.get("wardrobe", "outfits")
	for i in 2:
		var name: String = ["outfits", "colours"][i]
		var tab := _label(Rect2(430 + i * 112, 14, 104, 32), name.capitalize(), 14, "rgb(255, 228, 94)" if name == leaf else "rgb(216, 208, 245)")
		tab["bg"] = OPEN if name == leaf else SHUT
		View.on(tab, "@wardrobe:" + name)
	var purse := _label(Rect2(690, 14, 134, 32), _number(Store.gems) + " gems", 14, "rgb(174, 244, 255)")
	purse["bg"] = SHUT
	View.on(purse, "GemStore")
	if leaf == "colours":
		_colours()
	else:
		_outfits()


func _outfits() -> void:
	var hero: String = app.picked.get("dresser", _hero())
	var i := 0
	for other: String in Data.heroes:
		var key := _box(Rect2(20, 68 + i * 52, 50, 48), OPEN if other == hero else SHUT)
		_portrait(_box(key["rect"].grow(-3), "rgba(0, 0, 0, 0)"), Skins.face(other))
		if other == hero:
			_box(Rect2(20, 68 + i * 52, 4, 48), "rgb(255, 228, 94)")
		View.on(key, "@dresser:" + other)
		i += 1
	var on := Skins.outfit(hero)
	var shown: String = app.picked.get("look", on)
	if Skins.wearer(shown) != hero:
		shown = ""
	# The one being tried on.
	var rank := Skins.rank(shown) if shown != "" else ""
	_box(Rect2(78, 68, 262, 308), RANK_BACKS.get(rank, SHUT))
	_box(Rect2(78, 68, 262, 4), RANK_COLORS.get(rank, "rgb(109, 95, 174)"))
	var form: bool = app.picked.get("form", false)
	var strip := Skins.drawn(hero, "idle", shown, form) if shown != "" else "hero-%s-idle" % hero
	_picture_at(strip, Rect2(112, 74, 194, 132))
	_label(Rect2(82, 208, 254, 20), Skins.OUTFIT_NAMES[shown] if shown != "" else "%s's own clothes" % Data.heroes[hero]["name"], 17, "rgb(255, 255, 255)")
	_label(Rect2(82, 229, 254, 14), rank.to_upper() if shown != "" else "ALWAYS YOURS", 11, RANK_COLORS.get(rank, "rgb(154, 140, 214)"))
	if shown != "":
		var y := 247.0
		for line: String in _wrapped(Skins.TALES[shown], 34):
			_label(Rect2(82, y, 254, 13), line, 10, "rgb(216, 208, 245)")
			y += 13.0
		y += 5.0
		var gives := ["Its own trail and abilities"]
		if rank != "epic":
			gives.append("Wakes as you kill in a row")
			gives.append("Its own way to rise again")
		if rank == "mythic":
			gives[2] = "Second form after the first boss"
		for line: String in gives:
			_label(Rect2(82, y, 254, 13), "+ " + line, 11, "rgb(92, 240, 127)")
			y += 14.0
		if rank == "mythic":
			var turn := _label(Rect2(258, 78, 76, 24), "See form %d" % (1 if form else 2), 11, "rgb(255, 255, 255)")
			turn["bg"] = OPEN
			View.on(turn, "@form")
	var deal := _label(Rect2(92, 334, 234, 36), "", 15, "rgb(11, 8, 22)")
	var says := "Worn"
	var back := "rgb(92, 240, 127)"
	if shown == on:
		pass
	elif shown == "" or Skins.owned(shown):
		says = "Wear"
		back = "rgb(255, 228, 94)"
		View.on(deal, "@own_clothes:" + hero if shown == "" else "@outfit:" + shown)
	elif not Skins.sold(shown):
		says = "In the season pass"
		if Meta.Season.of().get("outfit", "") == shown:
			View.on(deal, "SeasonPass")
			back = "rgb(255, 228, 94)"
		else:
			says = "In a coming season pass"
			back = "rgb(154, 140, 214)"
			deal["op"] = 0.55
	elif not Meta.unlocked(hero):
		says = "Unlock %s first" % Data.heroes[hero]["name"]
		back = "rgb(154, 140, 214)"
		deal["op"] = 0.55
	else:
		says = "%s gems" % _number(Skins.price(shown))
		back = "rgb(255, 166, 46)"
		View.on(deal, "@outfit:" + shown if Store.gems >= Skins.price(shown) else "GemStore")
	deal["bg"] = back
	deal["t"][0]["s"] = says
	# All there is for this hero.
	var at := 0
	for id: String in [""] + Skins.OUTFITS[hero]:
		var place := Rect2(350 + at % 3 * 160, 68 + at / 3 * 156, 154, 150)
		var kind := Skins.rank(id) if id != "" else ""
		var mine := id == "" or Skins.owned(id)
		if id == shown:
			_box(place.grow(3), "rgb(255, 228, 94)")
		var card := _box(place, RANK_BACKS.get(kind, SHUT))
		_box(Rect2(place.position, Vector2(154, 4)), RANK_COLORS.get(kind, "rgb(109, 95, 174)"))
		_picture_at(Skins.drawn(hero, "idle", id) if id != "" else "hero-%s-idle" % hero, Rect2(place.position + Vector2(27, 8), Vector2(100, 98)))
		_label(Rect2(place.position + Vector2(2, 108), Vector2(150, 16)), Skins.OUTFIT_NAMES[id] if id != "" else "Own clothes", 12, RANK_COLORS.get(kind, "rgb(216, 208, 245)"))
		_label(Rect2(place.position + Vector2(2, 127), Vector2(150, 16)), "Worn" if id == on else "Yours" if mine else "%s gems" % _number(Skins.price(id)) if Skins.sold(id) else "Season pass", 12,
			"rgb(92, 240, 127)" if mine else "rgb(255, 255, 255)")
		View.on(card, "@look:" + id)
		at += 1


## Words cut into lines no longer than so many letters.
func _wrapped(words: String, most: int) -> Array:
	var lines := [""]
	for word: String in words.split(" "):
		if lines[-1].length() + word.length() + 1 > most:
			lines.append("")
		lines[-1] = (lines[-1] + " " + word).strip_edges()
	return lines


## Every colour a hero may wear, what earns it, and the one on now. A dye shows on their own clothes.
func _colours() -> void:
	var hero := _hero()
	var on := Skins.worn(hero)
	_portrait(_box(Rect2(52, 80, 160, 150), "rgba(0, 0, 0, 0)"), "hero-%s-idle" % hero)
	_label(Rect2(52, 232, 160, 18), String(Data.heroes[hero]["name"]).to_upper(), 15, "rgb(174, 244, 255)")
	_label(Rect2(32, 256, 200, 14), "Colours show on own clothes,", 11, "rgb(154, 140, 214)")
	_label(Rect2(32, 271, 200, 14), "not on outfits", 11, "rgb(154, 140, 214)")
	var y := 76.0
	for id: String in [""] + Skins.ALL.keys() + [Skins.OATH]:
		var free := id == "" or Skins.earned(id)
		var box := _box(Rect2(240, y, 544, 34), "rgb(54, 44, 92)" if id == on else "rgb(30, 24, 52)")
		var dye: Color = Color(0.75, 0.75, 0.82) if id == "" else Color(Skins.colour(id)[1], 1.0)
		_box(Rect2(250, y + 6, 22, 22), "rgb(%d, %d, %d)" % [dye.r8, dye.g8, dye.b8])
		_label(Rect2(282, y + 9, 130, 16), "Own colours" if id == "" else Skins.colour(id)[0], 13, "rgb(255, 228, 94)" if free else "rgb(154, 140, 214)")
		var asks := "Always yours"
		if id == Skins.OATH:
			asks = "Sworn by the Keeper's Oath"
		elif id != "":
			var row: Dictionary = Meta.achievements[Skins.ALL[id][2]]
			asks = row["text"]
			if not free:
				asks += "  %d/%d" % [mini(Meta.value_of(row["stat"]), int(row["goal"])), int(row["goal"])]
		_label(Rect2(420, y + 9, 250, 16), asks, 12, "rgb(216, 208, 245)")
		_label(Rect2(682, y + 9, 90, 16), "Worn" if id == on else "Wear" if free else "Locked", 13,
			"rgb(92, 240, 127)" if id == on else "rgb(255, 255, 255)" if free else "rgb(109, 95, 174)")
		if free and id != on:
			View.on(box, "@wear:" + (id if id != "" else "own"))
		y += 38.0


func _DailyQuests() -> void:
	var cards := _cards(["Slay 30 enemies", "Collect 500 coins", "Use 3 potions"])
	var picked := Meta.todays_quests()
	var button: Dictionary = view.first("Claim")
	var button_offset: Vector2 = button["rect"].position - cards[0]["rect"].position
	var button_node: Dictionary = view._copy(button, button["up"], Vector2.ZERO)
	for i in 3:
		var card: Dictionary = cards[i]
		var id: String = picked[i]
		var row: Dictionary = Meta.quests[id]
		var keep := []
		for kid: Dictionary in card["kids"]:
			if kid["rect"].position.x < card["rect"].position.x + button_offset.x - 4:
				keep.append(kid)
		card["kids"] = keep
		var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), card)
		view.set_text(texts[0], row["text"])
		view.set_bar(_bars(card)[0], Meta.quest_value(id) / float(row["goal"]))
		view.set_text(texts[1], "%d/%d" % [Meta.quest_value(id), row["goal"]])
		_icon_in(view.by_class("slot", card)[0], row["icon"])
		var right := button_node.duplicate()
		right["up"] = card
		right["rect"] = Rect2(card["rect"].position + button_offset, button_node["rect"].size)
		var label: Dictionary = button_node["t"][0].duplicate()
		label["rect"] = right["rect"]
		label["align"] = 1
		if Meta.quest_claimable(id):
			View.on(right, "@quest:" + id)
		else:
			right.erase("sh")
			right.erase("bg")
			right.erase("on")
			var done: bool = Meta.daily()["claimed"].has(id)
			label["s"] = "Done" if done else "%d %s" % [row["amount"], row["reward"]]
			label["c"] = TEXT_COLORS["gn" if done else "wh"]
		right["t"] = [label]
		card["kids"].append(right)
	var claimed: int = Meta.daily()["claimed"].size()
	var bonus: Dictionary = View.above(view.first("DAILY BONUS"), "pn")
	bonus["rect"] = Rect2(bonus["rect"].position, bonus["rect"].size + Vector2(0, 22))
	_label(Rect2(bonus["rect"].position.x, bonus["rect"].end.y - 22, bonus["rect"].size.x, 16), "3 gems + season XP", 12, "rgb(174, 244, 255)")
	_text("1 / 3 quests done", "%d / 3 quests done" % claimed)
	view.set_bar(_bars()[-1], claimed / 3.0)
	_text("Resets in 14:20:05", "Resets in " + Meta.clock())


## The picture and the words of a reward, so that the card says what is really given.
func _reward(slot: Dictionary, label: Dictionary, reward: Array) -> void:
	var kind: String = reward[0]
	if kind == "outfit":
		for icon: Dictionary in view.by_class("ic", slot):
			if not "i-check" in String(icon["cls"]):
				View.hide_node(icon)
		_portrait(slot, "hero-%s-idle-skin-%s" % [Skins.wearer(reward[1]), reward[1]])
		view.set_text(label, "Outfit")
		return
	_icon_in(slot, {"essence": "rune", "gems": "gem", "weapon": "chest"}[kind])
	view.set_text(label, String(reward[1]).capitalize() if kind == "weapon" else _number(int(reward[1])))


func _DailyLogin() -> void:
	var today := Meta.login_day()
	var ready := Meta.login_ready()
	var model_done: Dictionary = view.by_class("i-check")[0]
	var plain := String(view.first("DAY 1")["up"]["sh"])
	var lit := String(view.first("DAY 4")["up"]["sh"])
	var glow: String = view.first("DAY 4")["up"].get("filter", "")
	for i in 7:
		var card: Dictionary = view.first("DAY %d" % (i + 1))["up"]
		card["sh"] = lit if i == today and ready else plain
		card["filter"] = glow if i == today and ready else ""
		var prize: Dictionary = view.by_class("slot", card)[0]
		_reward(prize, card["kids"][card["kids"].find(prize) + 1], Meta.LOGIN[i])
		for check: Dictionary in view.by_class("i-check", card):
			View.hide_node(check, i >= today + (0 if ready else 1) and not (i < today))
		for label: Dictionary in view.by_text("TODAY", card):
			View.hide_node(label)
		if i < today and view.by_class("i-check", card).is_empty():
			var home: Rect2 = card["rect"]
			View.hide_node(view.clone_into(model_done, card, Vector2(home.get_center().x - 12, home.end.y - 34) - model_done["rect"].position), false)
	var cards: Array = range(7).map(func(n: int) -> Dictionary: return view.first("DAY %d" % (n + 1))["up"])
	var small: Rect2 = cards[0]["rect"]
	var big: Rect2 = cards[3]["rect"]
	if today != 3:
		cards[3]["rect"] = Rect2(big.position.x + (big.size.x - small.size.x) / 2, small.position.y, small.size.x, small.size.y)
		var at: Rect2 = cards[today]["rect"]
		cards[today]["rect"] = Rect2(at.get_center() - big.size / 2, big.size)
		var lit_back: Variant = cards[3].get("bg")
		cards[3]["bg"] = cards[today].get("bg")
		cards[today]["bg"] = lit_back
		for card: Dictionary in cards:
			if card.get("bg") == null:
				card.erase("bg")
	var button: Dictionary = view.first("Claim day 4")
	if ready:
		view.set_text(button, "Claim day %d" % (today + 1))
		View.on(button, "@login")
	else:
		view.set_text(button, "Come back tomorrow")
		View.on(button, "@menu")


func _SeasonPass() -> void:
	var level := Meta.season_level()
	var xp := int(Meta.season().get("xp", 0))
	var month: Dictionary = Meta.Season.of()
	var days: int = Meta.Season.days_left()
	_text("SEASON 1 · CRYPT", month["name"])
	var note := "%d %s left in the season" % [days, "day" if days == 1 else "days"]
	_picture_at("ui-season-banner", Rect2(36, 318, 240, 48))
	_label(Rect2(292, 334, 500, 18), note, 13, "rgb(216, 208, 245)")
	_text("LV 4", "LV %d" % level)
	var top := Meta.SEASON_FREE.size()
	var key := "SeasonPass:" + String(Meta.season()["id"])
	# It opens where the player has got to.
	if not app.picked.has(key):
		app.picked[key] = mini(level, top - 1) / 7
	var page := _page(key, top, 7, Vector2(376, 17))
	_text("420 / 1000", "%d / %d" % [xp % Meta.SEASON_STEP if level < top else Meta.SEASON_STEP, Meta.SEASON_STEP])
	view.set_bar(_bars()[-1], 1.0 if level >= top else (xp % Meta.SEASON_STEP) / float(Meta.SEASON_STEP))
	# Some rewards of the design bear the same figures: the numbers of the levels stand between the two rows.
	var numbers: Array = range(7).map(func(n: int) -> Dictionary:
		var same := view.by_text(str(n + 1))
		same.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(a["rect"].position.y - 166.0) < absf(b["rect"].position.y - 166.0))
		return same[0])
	var slots := view.by_class("slot")
	# Only the first levels of the design bear a tick.
	var ticked: Dictionary = slots.filter(func(slot: Dictionary) -> bool: return not view.by_class("i-check", slot).is_empty())[0]
	var tick: Dictionary = view.by_class("i-check", ticked)[0]
	var tick_home: Vector2 = ticked["rect"].position
	for i in slots.size():
		var pro := i >= 7
		var index := page * 7 + i % 7
		var slot: Dictionary = slots[i]
		if index >= top:
			var left: Array = slot["up"]["kids"]
			View.hide_node(left[left.find(slot) + 1])
			View.hide_node(slot)
			continue
		var taken := Meta.season_taken(("p%d" if pro else "f%d") % index)
		for check: Dictionary in view.by_class("i-check", slot):
			View.hide_node(check, not taken)
		if taken and view.by_class("i-check", slot).is_empty():
			View.hide_node(view.clone_into(tick, slot, slot["rect"].position - tick_home), false)
		var around: Array = slot["up"]["kids"]
		_reward(slot, around[around.find(slot) + 1], Meta.season_reward(pro, index))
		slot.erase("op")
		if pro and not Meta.season_pro():
			slot["op"] = 0.55
		if index < level:
			View.on(slot, "@season")
	for n in 7:
		var mark: Dictionary = numbers[n]
		var number: int = page * 7 + n
		view.set_text(mark, str(number + 1))
		_tint(mark, "gd" if number == level else "gn" if number < level else "dm")
		View.hide_node(mark, number >= top)
	var button := View.above(view.first("Unlock pro · 600"), "btn") if view.by_text("Unlock pro · 600").size() > 0 else {}
	if not button.is_empty():
		if Meta.season_waiting():
			view.set_text(view.first("Unlock pro · 600"), "Claim rewards")
			View.on(button, "@season")
		elif Meta.season_pro():
			view.set_text(view.first("Unlock pro · 600"), "Pro active")
			button.erase("on")
		else:
			view.set_text(view.first("Unlock pro · 600"), "Unlock pro · %d" % Meta.PRO_PRICE)
			View.on(button, "@pro" if Store.gems >= Meta.PRO_PRICE else "GemStore")


func _DailyDeal() -> void:
	var id := Meta.deal()
	var row := Data.weapon(id)
	var price: int = Meta.DEAL_PRICE[row["rarity"]]
	_picture(view.by_class("slot")[0], id)
	var title := _text("TOME OF ASH", String(row["name"]).to_upper())
	_tint(title, COLOR_NAMES[row["rarity"]])
	_text("Epic · Magic · start weapon", "%s · %s · for one run" % [String(row["rarity"]).capitalize(), String(row["template"]).capitalize()])
	_text("2 600", _number(price * 2))
	_text("1 300", _number(price))
	_text("Ends in 07:42:10", "Ends in " + Meta.clock())
	View.on(view.first("Later"), "@back")
	var buy := view.first("Buy · 1 300")
	if Meta.daily()["deal"]:
		view.set_text(buy, "Bought")
		buy.erase("on")
		buy["op"] = 0.55
	else:
		view.set_text(buy, "Buy · " + _number(price))
		View.on(buy, "@deal")
		_priced(buy)


func _Mailbox() -> void:
	var titles := ["Welcome gift", "Season 1 starts", "Update 1.1 notes", "Compensation"]
	var cards := titles.map(func(value: String) -> Dictionary: return View.above(view.first(value), "pn"))
	var all: Array = Meta.mails.keys()
	var chosen: String = app.picked.get("mail", all[0])
	var selected := String(cards[0]["sh"])
	var plain := String(cards[1]["sh"])
	var badge: Dictionary = view.by_class("bd", cards[0])[0]
	for i in cards.size():
		View.hide_node(cards[i], i >= all.size())
		if i >= all.size():
			continue
		var id: String = all[i]
		var row: Dictionary = Meta.mails[id]
		var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t") and not "bd" in String(n.get("cls", "")), cards[i])
		view.set_text(texts[0], row["title"])
		view.set_text(texts[1], row["from"])
		_icon_in(view.by_class("slot", cards[i])[0], row["icon"])
		cards[i]["sh"] = selected if id == chosen else plain
		View.on(cards[i], "@mail:" + id)
	View.hide_node(badge, Meta.section("mail").has(all[0]))
	var mail: Dictionary = Meta.mails[chosen]
	_text("Welcome, adventurer!", mail["title"])
	var body := view.first("Thanks for joining ETHERLANDS. Here is a small gift for your first descent.")
	view.set_text(body, mail["text"])
	var pills := view.by_class("pill").filter(func(p: Dictionary) -> bool: return view.by_class("plus", p).is_empty())
	var gifts := [int(mail["gems"]), int(mail["essence"])]
	for i in 2:
		View.hide_node(pills[i], gifts[i] == 0)
		view.set_text(pills[i], _number(gifts[i]))
	if gifts == [0, 0]:
		View.hide_node(view.first("ATTACHED"))
	var button := view.first("Claim all")
	if Meta.unread() == 0:
		view.set_text(button, "All read")
		button.erase("on")
		button["op"] = 0.55
	else:
		View.on(button, "@mail_all")


func _GemStore() -> void:
	_oath()
	var prices := {"80 gems": "gems_80", "500 gems": "gems_500", "1 200 gems": "gems_1200", "2 600 gems": "gems_2600"}
	for label: String in prices:
		var card := View.above(view.first(label), "pn")
		# The dollars drawn in the design are not the player's price: only Play knows that.
		var price: String = Store.prices.get(prices[label], "")
		for button: Dictionary in view.by_class("btn", card):
			view.set_text(button, price if price != "" else "…")
			_fit(button, price)
			button["op"] = 1.0 if price != "" else 0.55
			if price != "":
				View.on(button, "@buy:" + prices[label])
			else:
				button.erase("on")
		if price != "":
			View.on(card, "@buy:" + prices[label])
		else:
			card.erase("on")
	# A free daily gift for watching an ad (not in the design, asked for by the plan).
	var model: Dictionary = view.by_class("btn", View.above(view.first("80 gems"), "pn"))[0]
	var gift: Dictionary = view.clone_into(model, view.tree, Vector2.ZERO)
	var best: Rect2 = View.above(view.first("1 200 gems"), "pn")["rect"]
	var tag := _label(Rect2(best.position.x + 20, best.position.y - 9, best.size.x - 40, 16), "BEST VALUE", 11, "rgb(11, 8, 22)")
	tag["bg"] = "rgb(255, 166, 46)"
	_label(Rect2(302, 322, 240, 14), "DAILY GIFT", 11, "rgb(154, 140, 214)")
	# What the gems are for, beside them.
	var rail := _box(Rect2(560, 322, 264, 64), "rgb(66, 46, 22)")
	_box(Rect2(560, 322, 4, 64), "rgb(255, 196, 46)")
	_picture_at("hero-knight-idle-skin-wall", Rect2(568, 322, 64, 64))
	_picture_at("hero-rogue-idle-skin-kintsugi", Rect2(622, 322, 64, 64))
	_label(Rect2(690, 334, 126, 18), "OUTFITS", 16, "rgb(255, 228, 94)")
	_label(Rect2(690, 356, 126, 14), "Try them on", 11, "rgb(216, 208, 245)")
	View.on(rail, "Wardrobe")
	View.move(gift, Vector2(302, 338) - gift["rect"].position)
	gift["rect"] = Rect2(gift["rect"].position, Vector2(240, 48))
	var label: Dictionary = gift["t"][0]
	label["rect"] = gift["rect"]
	label["align"] = 1
	if Meta.daily()["gift"]:
		label["s"] = "Free gift: tomorrow"
		gift.erase("on")
		gift["op"] = 0.55
	else:
		label["s"] = "Free gift: take it" if Store.oath else "Free gift: watch an ad"
		View.on(gift, "@gift_ad")


## Prices of some currencies are long: the letters shrink until the button holds them.
func _fit(button: Dictionary, words: String) -> void:
	for part: Dictionary in button.get("t", []):
		part["px"] = minf(part["px"], (button["rect"].size.x - 10.0) / maxf(words.length() * 0.62, 1.0))


## The one thing bought for good: what an ad gives, without the ads.
func _oath() -> void:
	var price: String = Store.prices.get(Store.OATH, "")
	_box(Rect2(20, 66, 804, 58), "rgb(255, 228, 94)")
	var card := _box(Rect2(23, 69, 798, 52), "rgb(54, 44, 92)")
	_picture_at("it-rel-heartc", Rect2(36, 77, 36, 36))
	_label(Rect2(84, 75, 200, 18), "KEEPER'S OATH", 16, "rgb(255, 228, 94)")["t"][0]["align"] = 0
	_label(Rect2(84, 97, 520, 14), "No ads to rise, for the daily gift and for +25% essence. A colour of its own. Yours for good.", 11, "rgb(216, 208, 245)")["t"][0]["align"] = 0
	var ready := price != "" and not Store.oath
	var button := _label(Rect2(662, 77, 148, 36), "Sworn" if Store.oath else price if price != "" else "…", 15, "rgb(11, 8, 22)")
	_fit(button, price)
	button["bg"] = "rgb(92, 240, 127)" if Store.oath else "rgb(255, 166, 46)"
	if ready:
		View.on(button, "@buy:" + Store.OATH)
		View.on(card, "@buy:" + Store.OATH)
	elif not Store.oath:
		button["op"] = 0.55


func _ConfirmQuit() -> void:
	view.set_text(view.first("Your progress on this floor will be lost."), "Your progress is saved in this room.")
	view.set_text(view.first("You keep the coins and gems you already collected."), "You can continue it from the hall.")
	View.on(view.first("Stay"), "@back")
	View.on(view.first("Leave"), "@menu")


## The first launch: the guided run or straight to the hall.
func _TutorialOffer() -> void:
	view.set_text(view.first("LEAVE THE RUN?"), "NEW HERE?")
	_icon_in(view.tree, "star")
	view.set_text(view.first("Your progress on this floor will be lost."), "A short guided run shows how to fight.")
	view.set_text(view.first("You keep the coins and gems you already collected."), "It stays open in the hall for later.")
	var skip := view.first("Stay")
	view.set_text(skip, "Skip")
	View.on(skip, "@no_tutorial")
	var play := view.first("Leave")
	view.set_text(play, "Show me")
	View.on(play, "@tutorial")


func _ConnectionLost() -> void:
	View.on(view.first("Offline"), "@back")
	View.on(view.first("Retry"), "@clock" if app.wanted != "" else "@back")
	if app.wanted != "":
		_text("We cannot reach the server.", "This goes by the time of the network.")
		_text("Your progress is saved on this device. Check your network and try again.", "The dungeon itself is open without it. Check your network and try again.")


func _RateGame() -> void:
	View.on(view.first("Later"), "@back")
	View.on(view.first("Rate now"), "@rate")


func _settings() -> void:
	View.on(view.nodes(func(n: Dictionary) -> bool: return "btn" in String(n.get("cls", "")) and view.text_of(n) == "Back")[0], "@back")
	for tab: Dictionary in view.by_class("tab"):
		View.on(tab, "@tab:" + tab["href"])
	_text("ETHERLANDS v1.0.0", "ETHERLANDS v" + String(ProjectSettings.get_setting("application/config/version")))


## A row of the settings list by its label.
func _row(label: String) -> Dictionary:
	return View.above(view.first(label), "row")


func _toggle(label: String, key: String) -> void:
	var toggle: Dictionary = view.by_class("tg", _row(label))[0]
	for kid: Dictionary in toggle["kids"]:
		if kid.get("type", "") == "checkbox":
			kid["value"] = Meta.setting(key)
	View.on(toggle, "@flip:" + key)


func _slider(label: String, key: String) -> void:
	var row := _row(label)
	var slider: Dictionary = view.by_class("sl", row)[0]
	var value: float = Meta.setting(key)
	slider["value"] = value
	var number: Dictionary = view.nodes(func(n: Dictionary) -> bool: return view.text_of(n).is_valid_int(), row)[0]
	view.set_text(number, str(roundi(value * 100)))
	slider["readout"] = number
	View.on(slider, "@slide:" + key)


func _choice(label: String, key: String, options: Dictionary) -> void:
	var row := _row(label)
	var chips := options.keys().map(func(text: String) -> Dictionary: return view.by_text(text, row)[0])
	var styles := [null, null]
	for chip: Dictionary in chips:
		styles[1 if "on" in String(chip["cls"]).split(" ") else 0] = chip.duplicate()
	var i := 0
	for text: String in options:
		var chip: Dictionary = chips[i]
		var style: Dictionary = styles[1 if Meta.setting(key) == options[text] else 0]
		chip["sh"] = style.get("sh", "")
		chip["bg"] = style.get("bg", "rgb(23, 18, 41)")
		chip["t"][0]["c"] = style["t"][0]["c"]
		View.on(chip, "@set:%s:%s" % [key, var_to_str(options[text])])
		i += 1


func _SettingsAudio() -> void:
	_settings()
	# The narrator of the story has a row of its own under the effects; all of them stand closer for it.
	var rows := ["Master", "Music", "Effects", "Haptics", "Mute in background"].map(_row)
	var pitch: float = rows[1]["rect"].position.y - rows[0]["rect"].position.y
	var voice: Dictionary = view.clone(rows[2], Vector2.ZERO)
	view.set_text(view.nodes(func(n: Dictionary) -> bool: return view.text_of(n) == "Effects", voice)[0], "Narrator")
	rows.insert(3, voice)
	var top: float = rows[0]["rect"].position.y
	for i in rows.size():
		View.move(rows[i], Vector2(0, top + pitch * [0.0, 0.76, 1.52, 2.28, 3.08, 4.04][i] - rows[i]["rect"].position.y))
	_slider("Master", "master")
	_slider("Music", "music")
	_slider("Effects", "effects")
	_slider("Narrator", "voice")
	_toggle("Haptics", "haptics")
	_toggle("Mute in background", "mute_background")


func _SettingsControls() -> void:
	_settings()
	_choice("Joystick", "float_stick", {"Fixed": false, "Float": true})
	_slider("Size", "stick_size")
	_toggle("Left-handed", "left_handed")
	_toggle("Auto-aim", "auto_aim")
	_touch_preview()
	# Across the header from "Back": where the buttons stand and how large they are is arranged on a screen of its own.
	var back: Dictionary = view.nodes(func(n: Dictionary) -> bool: return "btn" in String(n.get("cls", "")) and view.text_of(n) == "Back")[0]
	var wide: float = back["rect"].size.x * 1.8
	var edit: Dictionary = view.clone(back, Vector2(View.SIZE.x - back["rect"].position.x * 2 - wide, 0))
	edit["rect"].size.x = wide
	edit["t"][0]["rect"] = edit["rect"]
	edit["t"][0]["align"] = 1
	view.set_text(edit, "Edit buttons")
	_icon_in(edit, "gear")
	View.on(edit, "@keys")


func _SettingsGraphics() -> void:
	_settings()
	_choice("Quality", "quality", {"Low": 0, "Medium": 1, "High": 2})
	_choice("Frame rate", "fps", {"30": 30, "60": 60})
	_toggle("Screen shake", "shake")
	_toggle("Damage numbers", "numbers")
	_toggle("Neon glow", "glow")


func _SettingsAccount() -> void:
	_settings()
	# The run journal leaves the phone only this way, by the player's hand.
	# No translations yet: the row that would offer them shows the story again.
	var tale := _row("Language")
	_text("Language", "The story")
	_text("English", "Watch again")
	View.hide_node(view.by_class("i-down", tale)[0])
	View.on(tale, "@story")
	_text("Synced 2 min ago", "Copied, now paste it" if app.picked.get("copied", false) else "Runs recorded: %d" % Journal.runs())
	_text("Cloud save", "Run log")
	View.on(view.first("Sync now"), "@copy_log")
	view.set_text(view.first("Sync now"), "Copy log")
	app.picked.erase("copied")
	View.on(view.first("Restore"), "@restore")
	View.on(view.first("Open"), "@privacy")
	View.on(view.first("View"), "@credits")


## Ids of a collection tab, discovered ones first.
## The design's mock buttons wear the pictures and colours of the ones in the run.
func _touch_preview() -> void:
	var weapon: String = Meta.start_weapon(_hero())
	var melee := String(Data.weapon(weapon)["template"]) == "melee"
	# Label -> picture, face, and the old lit and shaded edges against the new ones.
	var keys := {"Fire": ["ui-btn-sword" if melee else "ui-btn-aim", "", []],
		"Dodge": ["ui-btn-dash", "rgb(75, 63, 130)", ["201, 255, 216", "109, 95, 174", "37, 160, 74", "52, 41, 95"]],
		"Skill": ["", "rgb(255, 79, 192)", ["174, 244, 255", "255, 184, 236", "15, 143, 184", "196, 32, 143"]]}
	for name: String in keys:
		var key: Dictionary = view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == name)[0]
		key.erase("on")
		if keys[name][1] != "":
			key["bg"] = keys[name][1]
			var edges: Array = keys[name][2]
			key["sh"] = String(key["sh"]).replace(edges[0], edges[1]).replace(edges[2], edges[3])
		if keys[name][0] != "":
			View.set_sprite(view.by_class("ic", key)[0], keys[name][0])
	# The square key that changes weapons, with the one in the hands.
	var held := _box(Rect2(368, 265, 32, 32), "rgba(23, 18, 41, 0.6)")
	held["sh"] = "rgb(154, 140, 214) 0px 0px 0px 1px inset"
	held["sprite"] = weapon


func _catalogue(tab: String) -> Array:
	var table: Dictionary = {"weapons": Data.weapons, "enemies": Data.enemies, "bosses": Data.bosses, "items": Data.items}[tab]
	var seen := Meta.seen("enemies" if tab == "bosses" else tab)
	var found := table.keys().filter(func(id: String) -> bool: return seen.has(id))
	return found + table.keys().filter(func(id: String) -> bool: return not seen.has(id))


func _art(tab: String, id: String) -> String:
	return Data.bosses[id]["idle"] if tab == "bosses" else id


func _known(tab: String, id: String) -> bool:
	return Meta.seen("enemies" if tab == "bosses" else tab).has(id)


func _rarity(tab: String, id: String) -> String:
	if tab == "weapons":
		return Data.weapons[id]["rarity"]
	if tab == "items":
		return Data.items[id]["rarity"]
	return "legend" if tab == "bosses" else "common"


func _Collection() -> void:
	var tab: String = app.picked.get("tab", "weapons")
	var chips := {"Weapons": "weapons", "Enemies": "enemies", "Bosses": "bosses", "Items": "items"}
	var lit: Dictionary = view.first("Weapons").duplicate()
	var plain: Dictionary = view.first("Enemies").duplicate()
	for label: String in chips:
		var chip := view.first(label)
		var model: Dictionary = lit if chips[label] == tab else plain
		chip["bg"] = model["bg"]
		chip["sh"] = model["sh"]
		chip["t"][0]["c"] = model["t"][0]["c"]
		View.on(chip, "@collection:" + chips[label])
	var all := _catalogue(tab)
	var slots := view.by_class("slot")
	var page := _page("collection_" + tab, all.size(), slots.size(), Vector2(700, 318))
	var blank: Dictionary = slots[-1]
	var mark: Dictionary = blank["kids"][0]
	for i in slots.size():
		var index := page * slots.size() + i
		var slot: Dictionary = slots[i]
		View.hide_node(slot, index >= all.size())
		if index >= all.size():
			continue
		var id: String = all[index]
		var home: Rect2 = slot["rect"]
		slot["kids"] = []
		slot.erase("on")
		slot.erase("op")
		if _known(tab, id):
			_picture(slot, _art(tab, id))
			_outline(slot, SLOT_COLORS[RARITY_SLOT[_rarity(tab, id)]])
			View.on(slot, "@entry:" + id)
		else:
			slot.erase("sprite")
			slot["op"] = 0.55
			_outline(slot, SLOT_COLORS["r1"])
			view.clone_into(mark, slot, home.get_center() - mark["rect"].get_center())
	var found := all.filter(func(id: String) -> bool: return _known(tab, id))
	_text("17 / 200", "%d / %d" % [found.size(), all.size()])
	view.set_bar(_bars()[-1], found.size() / float(all.size()))
	var line := view.first("Common 9 · Rare 5 Epic 3 · Legend 0")
	var counts := {"common": 0, "rare": 0, "epic": 0, "legend": 0}
	for id: String in found:
		counts[_rarity(tab, id)] += 1
	view.set_text(line, "Common %d · Rare %d Epic %d · Legend %d" % [counts["common"], counts["rare"], counts["epic"], counts["legend"]])
	# What to do to make more weapons turn up.
	if tab == "weapons" and Unlocks.next() != "":
		var more: Dictionary = line.duplicate()
		more["rect"] = Rect2(line["rect"].position + Vector2(0, 48), line["rect"].size)
		# Two lines from the start, so that the words are wrapped to the panel.
		more["t"] = [line["t"][0].duplicate(), line["t"][0].duplicate()]
		more["t"][0]["rect"] = more["rect"]
		more["t"][1]["rect"] = Rect2(more["rect"].position + Vector2(0, 14), more["rect"].size)
		line["up"]["kids"].append(more)
		view.set_text(more, "New loot: " + Unlocks.next())


func _CollectionEntry() -> void:
	var tab: String = app.picked.get("tab", "weapons")
	var found := _catalogue(tab).filter(func(id: String) -> bool: return _known(tab, id))
	var id: String = app.picked.get("entry", "")
	if not id in found:
		id = found[0] if not found.is_empty() else String(Data.heroes[_hero()]["weapon"])
		if found.is_empty():
			tab = "weapons"
	var at := maxi(0, found.find(id))
	var rarity := _rarity(tab, id)
	var slot: Dictionary = view.by_class("slot")[0]
	_picture(slot, _art(tab, id))
	_outline(slot, SLOT_COLORS[RARITY_SLOT[rarity]])
	var title: String
	var kind: String
	var about: String
	var numbers: Array
	var table: Dictionary = {"weapons": Data.weapons, "enemies": Data.enemies, "bosses": Data.bosses, "items": Data.items}[tab]
	match tab:
		"weapons":
			var row := Data.weapon(id)
			title = row["name"]
			kind = row["template"]
			about = "Fires %d shot(s), %.1f times a second%s." % [int(row["pellets"]), row["rate"], "" if row["status"] == "" else ", inflicts " + row["status"]]
			numbers = [str(int(row["damage"])), str(int(row["reach"])), "%.1f/s" % row["rate"]]
		"items":
			title = table[id]["name"]
			kind = table[id]["kind"]
			about = Services.Loot.describe(id)
		"enemies":
			title = String(id).replace("-", " ").capitalize()
			kind = table[id]["behaviour"]
			about = "Lives in the %s." % table[id]["biome"]
			numbers = [str(int(table[id]["damage"])), "%d HP" % int(table[id]["hp"]), str(int(table[id]["speed"]))]
		"bosses":
			title = table[id]["title"]
			kind = table[id]["kind"]
			about = "Guards the %s." % table[id]["biome"]
			numbers = [str(int(table[id]["damage"])), str(int(table[id]["speed"])), str(int(table[id]["cost"]))]
	var captions: Array = {"weapons": ["Damage", "Range", "Rate"], "enemies": ["Damage", "Health", "Speed"], "bosses": ["Damage", "Speed", "Cost"]}.get(tab, [])
	var signs: Array = {"weapons": ["sword", "target", "speed"], "enemies": ["sword", "heart", "speed"], "bosses": ["sword", "speed", "coin"]}.get(tab, [])
	var heading := _text("ARCANE ORB", title.to_upper())
	_tint(heading, COLOR_NAMES[rarity])
	var chip := view.first("EPIC")
	var wider := 22.0
	chip["rect"] = Rect2(chip["rect"].position, chip["rect"].size + Vector2(wider, 0))
	for text: Dictionary in chip.get("t", []):
		text["rect"] = Rect2(text["rect"].position, text["rect"].size + Vector2(wider, 0))
	View.move(view.first("MAGIC"), Vector2(wider, 0))
	chip["bg"] = {"common": "rgb(176, 172, 196)", "rare": SLOT_COLORS["r3"], "epic": SLOT_COLORS["r4"], "legend": SLOT_COLORS["r5"]}[rarity]
	chip["sh"] = view.first("MAGIC")["sh"]
	_text("EPIC", rarity.to_upper() if tab in ["weapons", "items"] else {"enemies": "ENEMY", "bosses": "BOSS"}[tab])
	_text("MAGIC", kind.to_upper())
	_text("Fires three homing sparks that orbit before striking.", about)
	var stats := ["24", "3 EN", "1.4/s"].map(func(old: String) -> Dictionary: return view.first(old))
	for i in 3:
		View.hide_node(stats[i], numbers.is_empty())
		if not numbers.is_empty():
			view.set_text(stats[i], numbers[i])
			_icon_in(stats[i], signs[i])
			var spot: Rect2 = stats[i]["rect"]
			_label(Rect2(spot.position.x - 8, spot.end.y + 1, spot.size.x + 16, 12), captions[i], 10, "rgb(154, 140, 214)")
	var times := int(Meta.seen("enemies" if tab == "bosses" else tab).get(id, 0))
	var seen := _text("Found on floors 2–4 · Dropped 6 times", "Seen %d times" % times)
	if not numbers.is_empty():
		View.move(seen, Vector2(0, 8))
	var arrows := {"Previous": -1, "Next": 1}
	for label: String in arrows:
		var button: Dictionary = view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == label)[0]
		if not found.is_empty():
			View.on(button, "@entry:" + found[posmod(at + arrows[label], found.size())])
	var start := view.first("Set as start weapon")
	# Seen is not owned: only what waits for the next run or is forged can be set out with.
	if tab == "weapons" and Meta.start_weapons(_hero()).has(id):
		View.on(start, "@keep_start:" + id)
	elif tab == "weapons" and Meta.section("blueprints").has(id):
		view.set_text(start, "Forge it first")
		View.on(start, "Forge")
	else:
		View.hide_node(start)


# --- in the run -----------------------------------------------------------------------

func _Pause() -> void:
	View.on(view.first("Resume"), "@resume")
	View.on(view.first("Settings"), "SettingsAudio")
	var quit := view.first("Quit run")
	View.on(quit, "ConfirmQuit")
	# Nothing of the guided run is kept, so leaving it asks nothing.
	if run and run.mode == "tutorial":
		view.set_text(quit, "Skip tutorial")
		View.on(quit, "@leave_tutorial")
	if not run:
		return
	var hero: Node = run.hero()
	_hero_art(_images()[0], _hero())
	_text("KNIGHT · LV 12", "%s · LV %d" % [String(Data.heroes[_hero()]["name"]).to_upper(), _level()])
	var stats: Dictionary = run.stats()
	_text("3-2", stats["floor"])
	_text("04:12", stats["time"])
	_text("128", str(int(run.coins)))
	view.set_bar(_bars()[0], hero.hp / hero.max_hp)
	view.set_bar(_bars()[1], hero.energy / hero.max_energy)
	_build(hero)
	if OS.is_debug_build():
		View.on(view.first("PAUSED"), "@skip")
		View.on(view.first("WEAPONS"), "@weapon")


## The build at a glance: both weapons, then every buff and item; a tap says what it does.
func _build(hero: Node) -> void:
	var slots := view.by_class("slot")
	var note: Dictionary = view.clone_into(view.first("WEAPONS"), view.tree, Vector2.ZERO)
	note["rect"] = Rect2(27, 360, 790, 24)
	note["t"] = [note["t"][0].duplicate()]
	note["t"][0]["rect"] = note["rect"]
	note["t"][0]["align"] = 1
	note["t"][0]["c"] = TEXT_COLORS["wh"]
	var say := func(words: String) -> void:
		note["t"][0]["s"] = words
		view.queue_redraw()
	say.call(run.pact.words(run.contract) if run.pact.ALL.has(run.contract) else "Tap a weapon or a buff to see what it does")
	for i in 2:
		var id: String = hero.weapons[i]
		if id == "":
			View.hide_node(slots[i])
			continue
		var weapon: Dictionary = Data.weapon(id)
		_picture(slots[i], id)
		_outline(slots[i], SLOT_COLORS[RARITY_SLOT[weapon["rarity"]]])
		var element := String(weapon["element"])
		View.on(slots[i], say.bind("%s: %s%s, %s, damage %d" % [weapon["name"], element + " " if element != "" else "",
			String(weapon["title"]).to_lower(), weapon["does"] if weapon["perk"] == "" else weapon["perk"], int(weapon["damage"])]))
	# [sprite, words, rarity slot, how many]
	var owned: Array = []
	# Curses come first, so that their price is not forgotten.
	for id: String in run.curses:
		owned.append([Curses.ALL[id][3], Curses.words(id), "curse", 1])
	for id: String in run.boons:
		var boon: Array = Boons.ALL[id]
		owned.append([boon[2], "%s: %s" % [boon[0], boon[1]], "r%d" % (boon[3] + 1), 1])
	for id: String in hero.items:
		var words := "%s: %s" % [Data.items[id]["name"], run.loot.describe(id)]
		var same := owned.filter(func(o: Array) -> bool: return o[1] == words)
		if same.is_empty():
			owned.append([id, words, RARITY_SLOT[Data.items[id]["rarity"]], 1])
		else:
			same[0][3] += 1
	var model: Dictionary = slots[2]
	var parent: Dictionary = model["up"]
	var home := Vector2(parent["rect"].position.x, parent["rect"].position.y - 4)
	for i in range(2, slots.size()):
		View.remove(slots[i])
	# The panel reaches as low as the middle one, for four rows a finger can hit.
	var panel := View.above(parent, "pn")
	panel["rect"] = Rect2(panel["rect"].position, Vector2(panel["rect"].size.x, 354 - panel["rect"].position.y))
	for i in mini(owned.size(), 16):
		var slot: Dictionary = view.clone_into(model, parent, home + Vector2(i % 4 * 42, i / 4 * 36) - model["rect"].position)
		slot["rect"] = Rect2(slot["rect"].position, Vector2(36, 33))
		_picture(slot, owned[i][0])
		_outline(slot, SLOT_COLORS[owned[i][2]])
		var words: String = owned[i][1] + ("  x%d" % owned[i][3] if owned[i][3] > 1 else "")
		if i == 15 and owned.size() > 16:
			words = "and %d more" % (owned.size() - 15)
		View.on(slot, say.bind(words))


## The hero standing in a special room.
func _room_hero() -> void:
	for image: Dictionary in _images():
		if image["rect"].size.is_equal_approx(Vector2(96, 96)):
			_hero_art(image, _hero())


## The design draws a stick and a confirm key that do nothing in a shop.
func _declutter() -> void:
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.has("rect") and n["rect"].size.is_equal_approx(Vector2(84, 84)) and n["rect"].position.y > 250):
		View.hide_node(node)


func _SmithRoom() -> void:
	_portrait(_images()[0], "npc-smith-idle")
	_room_hero()
	_resources()
	View.on(view.nodes(func(n: Dictionary) -> bool: return n.get("label", "") == "Pause")[0], "@resume")
	_declutter()
	if not run:
		return
	var id: String = run.hero().weapon["id"]
	var name: String = Data.weapons[id]["name"]
	var cards := view.nodes(func(n: Dictionary) -> bool: return n.get("href", "") == "SmithRoom")
	cards[0].erase("on")
	View.hide_node(cards[1])
	_picture(view.by_class("slot", cards[0])[0], id)
	var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), cards[0])
	view.set_text(texts[0], name)
	view.set_text(texts[1], "+%d" % run.weapon_level)
	var damage: float = Data.weapon(id)["damage"]
	_text("Fire sword +2 → +3", "%s +%d → +%d" % [name, run.weapon_level, run.weapon_level + 1])
	_text("Damage 14 → 16", "Damage %d → %d" % [roundi(damage * (1.0 + 0.15 * run.weapon_level)), roundi(damage * (1.15 + 0.15 * run.weapon_level))])
	_text("110", str(app.services._smith_price()))
	View.on(view.first("Upgrade"), "@do:upgrade")
	_fuse_panel()


## Offered while the hero holds two weapons that make something better.
func _fuse_panel() -> void:
	var held: Array = run.hero().weapons
	var rarity := Forge.fused_rarity(held[0], held[1])
	if rarity == "":
		return
	var price: int = app.services.cost(Forge.FUSE_PRICE[rarity])
	_box(Rect2(604, 220, 222, 62), "rgb(36, 26, 66)")
	_label(Rect2(604, 224, 222, 16), "FUSE BOTH WEAPONS", 12, "rgb(154, 140, 214)")
	var button := _box(Rect2(616, 244, 198, 30), "rgb(255, 166, 46)")
	_label(button["rect"], "One %s weapon · %d" % [rarity.to_upper(), price], 14, "rgb(11, 8, 22)")
	View.on(view.tree["kids"][-1], "@do:fuse")


func _SmithDone() -> void:
	_portrait(_images()[0], "npc-smith-idle")
	_room_hero()
	_resources()
	_declutter()
	View.on(view.tree, "@resume")
	if not run:
		return
	var id: String = run.hero().weapon["id"]
	var cards := view.nodes(func(n: Dictionary) -> bool: return n.get("href", "") == "SmithRoom")
	View.hide_node(cards[1])
	_picture(view.by_class("slot", cards[0])[0], id)
	var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), cards[0])
	view.set_text(texts[0], Data.weapons[id]["name"])
	view.set_text(texts[1], "+%d" % run.weapon_level)
	_text("Fire sword +3", "%s +%d" % [Data.weapons[id]["name"], run.weapon_level])
	_text("Damage 16", "Damage %d" % roundi(Data.weapon(id)["damage"] * (1.0 + 0.15 * run.weapon_level)))


func _Oracle() -> void:
	_portrait(_images()[0], "npc-oracle-idle")
	var cards := {"Vital surge": "hp", "Storm touch": "damage", "Far sight": "weapon"}
	for label: String in cards:
		View.on(View.above(view.first(label), "pn"), "@do:bless:" + cards[label])
	_text("Storm touch", "Battle fury")
	_text("Attacks chain lightning", "+50% damage")
	_text("+30 max HP", "+42 max HP")
	_text("Far sight", "Fated arm")
	_text("Reveal the whole map", "A legendary weapon")
	_picture(view.by_class("ic")[2], "bl-13")
	View.hide_node(view.first("Decline"))


## Sets a line of a card, centred over the card's whole width.
func _across(line: Dictionary, card: Dictionary, value: String) -> void:
	var across := Rect2(card["rect"].position.x + 6, line["rect"].position.y, card["rect"].size.x - 12, line["rect"].size.y)
	line["rect"] = across
	line["t"][0]["rect"] = Rect2(across.position.x, line["t"][0]["rect"].position.y, across.size.x, line["t"][0]["rect"].size.y)
	line["t"][0]["align"] = 1
	view.set_text(line, value)


func _Boon() -> void:
	_portrait(_images()[0], "npc-oracle-idle")
	if not run:
		return
	var offers: Array = app.services.boons()
	var banishing: bool = app.services.banishing
	var places := [["Vital surge", "+30 max HP"], ["Storm touch", "Attacks chain lightning"], ["Far sight", "Reveal the whole map"]]
	for i in places.size():
		var card: Dictionary = View.above(view.first(places[i][0]), "pn")
		if i >= offers.size():
			View.hide_node(card)
			continue
		var row: Array = Boons.ALL[offers[i]]
		View.on(card, ("@do:banish:" if banishing else "@do:boon:") + offers[i])
		var slot: Dictionary = view.by_class("slot", card)[0]
		_picture(slot, row[2])
		var rarity: String = {2: "rare", 3: "epic", 4: "legend"}[row[3]]
		_outline(slot, SLOT_COLORS[RARITY_SLOT[rarity]])
		var title := view.first(places[i][0])
		var about := view.first(places[i][1])
		# A line has the whole card to itself, not only the width of the words it replaces.
		_across(title, card, row[0])
		_tint(title, COLOR_NAMES[rarity])
		_across(about, card, row[1])
		if banishing:
			_outline(card, SLOT_COLORS["curse"])
			var area: Rect2 = card["rect"]
			_label(Rect2(area.position.x, area.end.y - 17, area.size.x, 14), "REMOVE FROM THIS RUN", 11, "rgb(255, 93, 108)")
	if banishing:
		_text("Choose one power for the rest of the run.", "Tap a power to strike it from this run.")
	# Short of coins, gems will do.
	var by_gems: bool = run.coins < app.services.reroll_price() and Store.gems >= Services.REROLL_GEMS
	_offer_button(Rect2(212, 268, 200, 40), "Reroll  %d gems" % Services.REROLL_GEMS if by_gems else "Reroll  %d" % app.services.reroll_price(),
		"@do:reroll", by_gems or run.coins >= app.services.reroll_price())
	_offer_button(Rect2(432, 268, 200, 40), "Cancel" if banishing else "Banish  %d" % app.services.banish_price(), "@do:banishing", banishing or run.coins >= app.services.banish_price())
	_label(Rect2(212, 246, 420, 16), "Coins: %d" % int(run.coins), 12, "rgb(255, 228, 94)")


## A plain button added under the cards; dim when it cannot be paid for.
func _offer_button(rect: Rect2, words: String, action: String, ready: bool) -> void:
	var box := _box(rect, "rgb(59, 43, 112)")
	box["op"] = 1.0 if ready else 0.5
	View.on(box, action)
	var label := _label(Rect2(rect.position + Vector2(0, rect.size.y / 2 - 9), Vector2(rect.size.x, 18)), words, 14, "rgb(255, 255, 255)")
	label["op"] = box["op"]


func _Captive() -> void:
	var held: Dictionary = Captives.ALL[app.services.prisoner()]
	_dialog(held["sprite"], held["portrait"], held["title"], held["plea"], "Set free", "@do:free", false)


## The strange spirits use the captive's dialog.
func _Mystic() -> void:
	var spirit: String = run.cells[run.at].get("spirit", "orb") if run else "orb"
	var offer: Array = Services.SPIRIT_OFFERS[spirit]
	# The seraph is no man: its bust reads as one, so it shows its true shape.
	var shape := "npc-oph-idle" if spirit == "seraph" else "npc-%s-idle" % spirit
	_dialog(shape, shape if spirit == "seraph" else "por-myst-" + spirit, offer[0], offer[1], "Accept", "@do:mystic", spirit in Services.ASKING)
	if spirit == "seraph":
		var frame: Dictionary = _images()[1]
		frame["grad"] = "radial-gradient(circle, rgb(122, 74, 24) 0%, rgb(11, 8, 22) 90%)"
		frame["sh"] = "rgb(255, 166, 46) 0px 0px 0px 3px inset"


func _Secret() -> void:
	_dialog("it-coin-gold", "it-coin-gold", "SECRET STASH", "A pile of forgotten coins.", "Take 40 coins", "@do:secret", false)


## The bookie's three bets, on the oracle's three cards.
func _Bets() -> void:
	_portrait(_images()[0], "npc-bookie-idle")
	_text("THE ORACLE SPEAKS", "PLACE YOUR BET")
	_text("Choose one blessing for this run.", "Win: more essence. Lose: as much is taken.")
	var cards := [["Vital surge", "+30 max HP"], ["Storm touch", "Attacks chain lightning"], ["Far sight", "Reveal the whole map"]]
	var offers: Array = app.run.pact.offers()
	var icons := view.by_class("ic")
	for i in cards.size():
		var id: String = offers[i]
		var row: Dictionary = app.run.pact.ALL[id]
		var panel := View.above(view.first(cards[i][0]), "pn")
		View.on(panel, "@do:pact:" + id)
		var title: Dictionary = view.first(cards[i][0])
		var goal: Dictionary = view.first(cards[i][1])
		_across(title, panel, "x%.1f  %s" % [row["mult"], row["name"]])
		_across(goal, panel, app.run.pact.goal(id, app.run.pact.limit_of(id)))
		_picture(icons[i], app.run.pact.ICONS[row["watch"]])
	_text("Decline", "Not now")
	View.on(view.first("Not now"), "@resume")


func _CurseOffer() -> void:
	var id: String = app.run._shrine_curse()
	if id == "":
		return
	var curse: Array = Curses.ALL[id]
	_offer_card(curse[3], String(curse[0]).to_upper(), "A curse stays with you for the whole run.",
		"Gift: " + curse[1], "Price: " + curse[2], "@do:curse")


## A pop-up in the frame of the pack: the picture, what is asked, the gain and the price.
func _offer_card(picture: String, title: String, asked: String, gain: String, price: String, action: String) -> void:
	view.set_text(view.first("LEAVE THE RUN?"), title)
	var icons := view.by_class("ic")
	if not icons.is_empty():
		_picture(icons[0], picture)
	view.set_text(view.first("Your progress on this floor will be lost."), asked)
	var line := view.first("You keep the coins and gems you already collected.")
	view.set_text(line, gain)
	line["t"][0]["c"] = "rgb(92, 240, 127)"
	_label(Rect2(233, 219, 378, 20), price, 16, "rgb(255, 93, 108)")
	var no := view.first("Stay")
	view.set_text(no, "Decline")
	View.on(no, "@resume")
	var yes := view.first("Leave")
	view.set_text(yes, "Accept")
	View.on(yes, action)


func _dialog(figure: String, portrait: String, title: String, words: String, yes: String, action: String, refusable := true) -> void:
	_portrait(_images()[0], figure if SpriteLibrary.has(figure) else portrait)
	_portrait(_images()[1], portrait)
	_text("PRISONER", title)
	_text("Please, free me! I will fight at your side.", words)
	var button := view.first("Free him")
	view.set_text(button, yes)
	View.on(button, action)
	var leave := view.first("Leave")
	View.on(leave, "@resume")
	if not refusable:
		# A gift is not refused: one button, in the middle of where the two stood.
		_alone(button, leave)


## Leaves one button of two and puts it in the middle of the place both had.
func _alone(kept: Dictionary, other: Dictionary) -> void:
	var a := View.above(kept, "btn")
	var b := View.above(other, "btn")
	if a.is_empty() or b.is_empty():
		a = kept
		b = other
	var both: Rect2 = a["rect"].merge(b["rect"])
	View.hide_node(b)
	View.move(a, both.get_center() - a["rect"].get_center())


func _RunDefeat() -> void:
	var values: Dictionary = app.result
	_hero_art(_images()[0], _hero())
	_images()[0]["filter"] = "brightness(0.55)"
	var blame := String(values.get("blame", ""))
	var floor_name: String = values.get("floor", "1-1")
	# Higher and smaller than drawn, so that the lines below have room to breathe.
	var fallen: Dictionary = _images()[0]
	fallen["rect"] = Rect2(366, 90, 112, 112)
	var kept := view.first("+420 kept")
	View.move(kept, Vector2(0, -20))
	var where := floor_name if values.get("mode", "") == "arena" else "the last floor" if floor_name.ends_with("-3") else "floor " + floor_name
	var line := _text("Slain by Iron Knight on floor 3-2", "Slain by %s on %s" % [blame, where] if blame != "" else "Fallen on %s" % where)
	_fallen_notes(line, values)
	_text("+420 kept", "+%d kept" % int(values.get("essence", 0)))
	View.on(view.first("Give up"), "RunStats")
	var revive := view.first("20 Revive")
	view.set_text(revive, "Revive")
	for icon: Dictionary in view.by_class("i-gem"):
		View.hide_node(icon)
	View.on(revive, "ReviveOffer")
	# One life in these runs: the way on is the only button.
	if values.get("mode", "") in ["arena", "endless"] or values.get("burnt", false):
		view.set_text(revive, "Continue")
		View.on(revive, "RunStats")
		View.hide_node(view.first("Give up"))
		View.move(revive, Vector2(422 - revive["rect"].get_center().x, 0))


## What the run gathered, and how near the next thing to buy is.
func _fallen_notes(model: Dictionary, values: Dictionary) -> void:
	var gathered := "Foes %d   Bosses %d   Buffs %d   Time %s" % [values.get("kills", 0), values.get("bosses", 0),
		values.get("boons", []).size(), values.get("time", "00:00")]
	var have := int(Meta.data()["essence"]) + int(values.get("essence", 0))
	var goal := ""
	var cheapest := 0
	for id: String in Altar.NODES:
		var price := Altar.price(id)
		if price > 0 and (cheapest == 0 or price < cheapest):
			cheapest = price
			var title: String = Altar.NODES[id][0]
			goal = "You can buy %s at the Altar now" % title if have >= price else "%d more essence for %s" % [price - have, title]
	var lines := [gathered, goal]
	for i in lines.size():
		if lines[i] == "":
			continue
		var note: Dictionary = view.clone(model, Vector2(0, 262 + i * 22 - model["rect"].position.y))
		view.set_text(note, lines[i])
		if i == 1:
			note["t"][0]["c"] = TEXT_COLORS["gd"]


func _ReviveOffer() -> void:
	_text("86 gems", "%d gems" % Store.gems)
	View.on(view.first("No thanks"), "RunStats")
	View.on(view.first("Revive · 20"), "@revive")
	if Store.gems < 20:
		view.first("Revive · 20")["op"] = 0.55
	# The second way back: a rewarded ad.
	var model := view.first("No thanks")
	var panel := View.above(model, "pn")
	var ad: Dictionary = view.clone(model, Vector2(0, model["rect"].size.y + 10))
	var wide: float = view.first("Revive · 20")["rect"].end.x - model["rect"].position.x
	ad["rect"] = Rect2(ad["rect"].position, Vector2(wide, ad["rect"].size.y))
	view.set_text(ad, "Watch an ad")
	ad["t"][0]["rect"] = ad["rect"]
	ad["t"][0]["align"] = 1
	var grow: float = model["rect"].size.y + 10
	panel["rect"] = Rect2(panel["rect"].position, panel["rect"].size + Vector2(0, grow))
	View.move(panel, Vector2(0, -grow / 2))
	View.on(ad, "@revive_ad")
	if Store.oath:
		view.set_text(ad, "Rise by the oath")


func _RunVictory() -> void:
	var values: Dictionary = app.result
	_hero_art(_images()[0], _hero())
	_text("5 / 5", "5 / 5")
	_text("14:32", values.get("time", "00:00"))
	_text("COINS", "ESSENCE")
	_text("+1 240", "+" + _number(int(values.get("essence", 0))))
	View.on(view.first("Continue"), "RunStats")


func _RunStats() -> void:
	var values: Dictionary = app.result
	var map := {"3-2": values.get("floor", "1-1"), "08:42": values.get("time", "00:00"), "137": str(values.get("kills", 0)),
		"1": str(values.get("bosses", 0)), "12 480": _number(values.get("dealt", 0)), "960": _number(values.get("taken", 0)),
		"1 240": _number(int(values.get("essence", 0))), "x24": "x%d" % values.get("best_combo", 0)}
	var nodes := {}
	for old: String in map:
		nodes[old] = view.first(old)
	for old: String in map:
		view.set_text(nodes[old], map[old])
	_text("Coins collected", "Essence earned")
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.has("t") and n["rect"].position.y > 80 and n["rect"].end.y < 270):
		var shift := -16.0 if node["rect"].get_center().x < 421 else 12.0
		# Only the values move left; the names of the left column stay by their icons.
		if shift > 0 or node["rect"].size.x < 80:
			View.move(node, Vector2(shift, 0))
	for node: Dictionary in view.nodes(func(n: Dictionary) -> bool: return n.has("rect") and n["rect"].position.x > 423 and n["rect"].position.x < 470 and n["rect"].size.x <= 30):
		View.move(node, Vector2(12, 0))
	View.on(view.first("Next"), "RunRewards")


func _RunRewards() -> void:
	var values: Dictionary = app.result
	var bonus := int(values.get("bonus", 0))
	var earned := int(values.get("essence", 0))
	_text("+1 240", "+" + _number(earned + bonus + int(values.get("extra", 0))))
	if bonus > 0:
		_text("REWARDS", "FIRST VICTORY!")
	_text("+3", "+%d" % values.get("gems", 0))
	var level := _level()
	_text("LV 12 → 13", "LV %d → %d" % [values.get("level_before", level), level])
	_text("+340 XP", "+%d XP" % values.get("xp", 0))
	var picture: Dictionary = _images()[0]
	var total := int(Meta.data()["xp"]) - 125 * level * (level - 1)
	var area: Rect2 = picture["rect"]
	View.hide_node(picture)
	_box(Rect2(area.position + Vector2(0, 6), Vector2(area.size.x, 16)), "rgb(109, 95, 174)")
	_box(Rect2(area.position + Vector2(2, 8), Vector2(area.size.x - 4, 12)), "rgb(11, 8, 22)")
	_box(Rect2(area.position + Vector2(2, 8), Vector2((area.size.x - 4) * clampf(total / (250.0 * level), 0.0, 1.0), 12)), "rgb(92, 240, 127)")
	_label(Rect2(area.position + Vector2(0, 28), Vector2(area.size.x, 16)), "%d XP to level %d" % [250 * level - total, level + 1], 13, "rgb(154, 140, 214)")
	View.on(view.first("Collect"), "@next")
	if values.get("doubled", false) or earned <= 0 or int(Meta.daily().get("ads", 0)) >= 5:
		return
	# A quarter more essence with a rewarded ad.
	var model := view.first("Collect")
	var ad: Dictionary = view.clone(model, Vector2.ZERO)
	View.move(model, Vector2(130, 0))
	View.move(ad, Vector2(-130, 0))
	view.set_text(ad, "+25%: ad")
	View.on(ad, "@double_ad")


func _RunChest() -> void:
	var offers: Array = app.result.get("chest", [])
	var cards := ["Rust pistol", "Arcane orb", "Fire sword"].map(func(label: String) -> Dictionary: return View.above(view.first(label), "pn"))
	var chosen: int = app.picked.get("chest", 1)
	var plain := String(cards[0]["sh"])
	var lit := String(cards[1]["sh"])
	var glow: String = cards[1].get("filter", "")
	for i in mini(3, offers.size()):
		var id: String = offers[i]
		var row: Dictionary = Data.weapons[id]
		var slot: Dictionary = view.by_class("slot", cards[i])[0]
		_picture(slot, id)
		_outline(slot, SLOT_COLORS[RARITY_SLOT[row["rarity"]]])
		# The frame of the card shows the choice; the ring drawn on one slot stays off.
		_select(slot, slot, false)
		var texts := view.nodes(func(n: Dictionary) -> bool: return n.has("t"), cards[i])
		_shrink(texts[0], String(row["name"]), 160)
		view.set_text(texts[0], row["name"])
		_tint(texts[0], COLOR_NAMES[row["rarity"]])
		view.set_text(texts[1], String(row["rarity"]).capitalize())
		cards[i]["sh"] = lit if i == chosen else plain
		cards[i]["filter"] = glow if i == chosen else ""
		View.on(cards[i], "@chest:%d" % i)
	View.on(view.first("Take"), "@take_reward")
	if chosen >= offers.size():
		return
	# What the weapon in the gold frame does.
	var picked: Dictionary = Data.weapon(offers[chosen])
	var words := "%s  ·  Damage %d  ·  Attacks/s %.1f" % [String(picked["template"]).to_upper(),
		float(picked["damage"]) * int(picked["pellets"]), float(picked["rate"])]
	if picked["element"] != "":
		words += "  ·  " + String(picked["element"]).to_upper()
	_label(Rect2(122, 290, 600, 18), words, 14, "rgb(230, 224, 255)")


func _NewRecord() -> void:
	var values: Dictionary = app.result
	_text("Deepest floor: 5-1", "Deepest floor: " + values.get("floor", "1-1"))
	var before: int = values.get("best_before", 0)
	_text("Previous best: 4-3", "Previous best: %d-%d" % [before / 10, before % 10] if before > 0 else "Your first record")
	var home := view.first("Back to menu")
	view.set_text(home, "Continue")
	View.on(home, "@home")
