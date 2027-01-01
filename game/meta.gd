extends RefCounted
## Progress around the runs: achievements, daily things, season pass, mail, collection, settings.
## Everything lives in SaveGame.data; numbers read back from JSON are cast where used.

const Season := preload("res://game/season.gd")
const Clock := preload("res://game/clock.gd")
const Skins := preload("res://game/skins.gd")
const Data_ := preload("res://autoload/data.gd")
const Save := preload("res://autoload/save_game.gd")

const SEASON_STEP := 1000
## As much as the pack of 500 holds.
const PRO_PRICE := 500
## Heroes beyond the first, in the order they are meant to be opened; essence.
const HERO_PRICE := {"mage": 1200, "archer": 2500, "rogue": 4500, "priest": 7000, "engineer": 10000}
## Free and PRO reward of every season level: kind, amount. PRO gives looks and gems, never strength.
const SEASON_FREE := [["essence", 40], ["essence", 50], ["gems", 2], ["essence", 60], ["weapon", "rare"],
	["essence", 60], ["essence", 70], ["gems", 3], ["essence", 80], ["gems", 5],
	["essence", 80], ["essence", 90], ["gems", 3], ["essence", 100], ["weapon", "rare"],
	["essence", 100], ["essence", 110], ["gems", 4], ["essence", 120], ["gems", 5],
	["essence", 130], ["essence", 140], ["gems", 5], ["essence", 150], ["weapon", "epic"]]
const SEASON_PRO := [["gems", 5], ["gems", 5], ["gems", 5], ["gems", 5], ["gems", 20],
	["gems", 5], ["gems", 5], ["gems", 5], ["gems", 5], ["gems", 25],
	["gems", 5], ["gems", 5], ["gems", 5], ["gems", 5], ["gems", 30],
	["gems", 5], ["gems", 5], ["gems", 5], ["gems", 5], ["gems", 35],
	["gems", 5], ["gems", 5], ["gems", 5], ["gems", 5], ["outfit", ""]]
## In place of an outfit the player has, or of one the season has none of.
const INSTEAD_OF_OUTFIT := 300
const LOGIN := [["essence", 30], ["essence", 50], ["gems", 2], ["essence", 70], ["essence", 100], ["gems", 5], ["weapon", "epic"]]
const QUEST_XP := 140
const DEAL_PRICE := {"rare": 100, "epic": 200, "legend": 400}
## Start-of-run gifts the hero can carry, by id.
const CARRY := {"potion": "Health potion", "energy": "Energy potion", "bomb": "Bomb", "scroll": "Map scroll"}
const DEFAULTS := {"master": 0.8, "music": 0.6, "effects": 0.9, "voice": 1.0, "haptics": true, "mute_background": true,
	"float_stick": true, "stick_size": 0.7, "left_handed": false, "auto_aim": true, "keys": {},
	"quality": 2, "fps": 60, "shake": true, "numbers": true, "glow": true}

static var achievements: Dictionary = Data_.load_table("achievements")
static var quests: Dictionary = Data_.load_table("quests")
static var mails: Dictionary = Data_.load_table("mail")


static func data() -> Dictionary:
	return SaveGame.data


static func save() -> void:
	SaveGame.save()


static func section(key: String) -> Dictionary:
	if not data().has(key):
		data()[key] = {}
	return data()[key]


## Today by the network, "" while it is not known.
static func day() -> String:
	return Clock.date()


static func clock() -> String:
	var left := Clock.seconds_to_midnight()
	return "%02d:%02d:%02d" % [left / 3600, left / 60 % 60, left % 60]


static func setting(key: String) -> Variant:
	return section("settings").get(key, DEFAULTS[key])


static func set_setting(key: String, value: Variant) -> void:
	section("settings")[key] = value
	save()


# --- wallet ---

static func give(kind: String, amount: Variant) -> void:
	match kind:
		"essence":
			data()["essence"] += int(amount)
		"gems":
			Store.add(int(amount))
		"outfit":
			if Skins.wearer(amount) == "" or not Skins.award(amount):
				Store.add(INSTEAD_OF_OUTFIT)
		"weapon":
			var pool: Array = Data.weapons.keys().filter(func(id: String) -> bool:
				return Data.weapons[id]["rarity"] == amount and not seen("weapons").has(id))
			if pool.is_empty():
				data()["essence"] += 100
			else:
				var id: String = pool[randi() % pool.size()]
				gift(id)
	save()


static func pay(essence: int) -> bool:
	if data()["essence"] < essence:
		return false
	data()["essence"] -= essence
	save()
	return true


# --- counters and collection ---

static func count(stat: String, amount := 1) -> void:
	var stats := section("stats")
	stats[stat] = int(stats.get(stat, 0)) + amount
	# What is done without a network belongs to no day.
	if not Clock.known():
		return
	var today := today_stats()
	today[stat] = int(today.get(stat, 0)) + amount


static func best(stat: String, value: int) -> void:
	var stats := section("stats")
	stats[stat] = maxi(int(stats.get(stat, 0)), value)
	if stat == "best_combo" and Clock.known():
		var today := today_stats()
		today["combo_today"] = maxi(int(today.get("combo_today", 0)), value)


static func today_stats() -> Dictionary:
	var daily := section("daily")
	if daily.is_empty() or (Clock.known() and daily.get("day", "") != day()):
		daily.clear()
		daily.merge({"day": day(), "stats": {}, "claimed": [], "deal": false, "gift": false})
	return daily["stats"]


static func daily() -> Dictionary:
	today_stats()
	return data()["daily"]


static func seen(kind: String) -> Dictionary:
	var all := section("seen")
	if not all.has(kind):
		all[kind] = {}
	return all[kind]


static func discover(kind: String, id: String) -> void:
	var list := seen(kind)
	list[id] = int(list.get(id, 0)) + 1


static func value_of(stat: String) -> int:
	match stat:
		"best_floor", "runs", "wins":
			return int(data()[stat])
		"kills":
			return int(data()["total_kills"])
		"weapons", "enemies", "items":
			return seen(stat).size()
		"level":
			return Save.level_for(data()["xp"])
		"talents":
			var total := 0
			for list: Array in data()["talents"].values():
				total += list.size()
			return total
	return int(section("stats").get(stat, 0))


# --- achievements ---

static func done(id: String) -> bool:
	return value_of(achievements[id]["stat"]) >= int(achievements[id]["goal"])


static func claimed(id: String) -> bool:
	return section("achieved").has(id)


static func claim(id: String) -> void:
	if done(id) and not claimed(id):
		section("achieved")[id] = true
		give(achievements[id]["reward"], achievements[id]["amount"])


## Achievements that became complete and were not announced yet.
static func fresh() -> Array:
	var told := section("told")
	var found := []
	for id: String in achievements:
		if not told.has(id) and done(id):
			told[id] = true
			found.append(id)
	return found


static func unclaimed() -> int:
	return achievements.keys().filter(func(id: String) -> bool: return done(id) and not claimed(id)).size()


# --- daily quests, login, deal ---

## Three quests, the same for the whole day.
static func todays_quests() -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash(day())
	var pool: Array = quests.keys()
	var picked := []
	while picked.size() < 3:
		picked.append(pool.pop_at(random.randi() % pool.size()))
	return picked


static func quest_value(id: String) -> int:
	return mini(int(today_stats().get(quests[id]["stat"], 0)), int(quests[id]["goal"]))


static func quest_claimable(id: String) -> bool:
	return Clock.known() and quest_value(id) >= int(quests[id]["goal"]) and not daily()["claimed"].has(id)


static func claim_quest(id: String) -> void:
	if not quest_claimable(id):
		return
	daily()["claimed"].append(id)
	give(quests[id]["reward"], quests[id]["amount"])
	season_xp(QUEST_XP)
	if daily()["claimed"].size() == 3:
		give("gems", 3)
		season_xp(QUEST_XP * 2)


static func login_day() -> int:
	return int(section("login").get("count", 0)) % 7


static func login_ready() -> bool:
	return Clock.known() and section("login").get("day", "") != day()


static func claim_login() -> void:
	if not login_ready():
		return
	var reward: Array = LOGIN[login_day()]
	section("login")["count"] = int(section("login").get("count", 0)) + 1
	section("login")["day"] = day()
	count("logins")
	give(reward[0], reward[1])


static func deal() -> String:
	var random := RandomNumberGenerator.new()
	random.seed = hash(day() + "deal")
	var pool: Array = Data.weapons.keys().filter(func(id: String) -> bool: return DEAL_PRICE.has(Data.weapons[id]["rarity"]))
	return pool[random.randi() % pool.size()]


static func buy_deal() -> bool:
	var id := deal()
	if not Clock.known() or daily()["deal"] or not pay(DEAL_PRICE[Data.weapons[id]["rarity"]]):
		return false
	daily()["deal"] = true
	gift(id)
	save()
	return true


## The network has told the time: what waited for it is counted.
static func time_known() -> void:
	var later := int(data().get("season_later", 0))
	data().erase("season_later")
	today_stats()
	if later > 0:
		season_xp(later)


# --- season pass ---

## What the player has done in the season that is on. A new month starts it over; what
## was earned and not collected is handed over first.
static func season() -> Dictionary:
	var held := section("season")
	# The last one known stands until the network has told the time.
	if not Clock.known():
		return held
	var now: String = Season.month()
	var month := String(held.get("id", ""))
	if month == now:
		return held
	if month == "":
		held["id"] = now
		return held
	var old := held.duplicate(true)
	# Started over before anything is paid: paying may come back here.
	held.clear()
	held["id"] = now
	var pro: bool = old.get("pro", false) or Store.pro_month == month
	for reward: Array in _season_rewards(old, mini(int(old.get("xp", 0)) / SEASON_STEP, SEASON_FREE.size()), pro):
		give(reward[0], reward[1])
	save()
	return held


## What a level gives; the outfit is the one of that season, or gems when it has none to give.
static func season_reward(pro: bool, index: int, which := "") -> Array:
	var reward: Array = (SEASON_PRO if pro else SEASON_FREE)[index]
	if reward[0] != "outfit":
		return reward
	var id: String = Season.of(which if which != "" else String(section("season").get("id", "")))["outfit"]
	return ["outfit", id] if Skins.wearer(id) != "" else ["gems", INSTEAD_OF_OUTFIT]


## Marks what is reached and not taken as taken, and returns it.
static func _season_rewards(held: Dictionary, level: int, pro: bool) -> Array:
	if not held.has("taken"):
		held["taken"] = []
	var out: Array = []
	for i in level:
		for paid: bool in [false, true]:
			var key := "%s%d" % ["p" if paid else "f", i]
			if held["taken"].has(key) or (paid and not pro):
				continue
			held["taken"].append(key)
			out.append(season_reward(paid, i, held["id"]))
	return out


## Experience earned without a network is kept and counts as soon as the month is known.
static func season_xp(amount: int) -> void:
	if not Clock.known():
		data()["season_later"] = int(data().get("season_later", 0)) + amount
		save()
		return
	season()["xp"] = int(season().get("xp", 0)) + amount
	save()


static func season_level() -> int:
	return mini(int(season().get("xp", 0)) / SEASON_STEP, SEASON_FREE.size())


static func season_pro() -> bool:
	var held := season()
	return held.has("id") and Store.pro_month == held["id"] or held.get("pro", false)


static func season_taken(key: String) -> bool:
	return season().get("taken", []).has(key)


static func season_collect() -> void:
	var held := season()
	for reward: Array in _season_rewards(held, season_level(), season_pro()):
		give(reward[0], reward[1])
	save()


static func season_waiting() -> bool:
	for i in season_level():
		if not season_taken("f%d" % i) or (season_pro() and not season_taken("p%d" % i)):
			return true
	return false


static func buy_pro() -> bool:
	if not Clock.known() or season_pro() or not Store.spend(PRO_PRICE):
		return false
	Store.set_pro(Season.month())
	return true


# --- mail ---

static func unread() -> int:
	return mails.keys().filter(func(id: String) -> bool: return not section("mail").has(id)).size()


static func claim_mail(id: String) -> void:
	if section("mail").has(id):
		return
	section("mail")[id] = true
	give("gems", mails[id]["gems"])
	give("essence", mails[id]["essence"])


# --- heroes and loadout ---

static func unlocked(hero: String) -> bool:
	return not HERO_PRICE.has(hero) or section("heroes").has(hero)


## The others can be won over only after the first passage of the dungeon, when the knight has taken the throne.
static func heroes_open() -> bool:
	return int(SaveGame.data.get("cleared", -1)) >= 0


static func unlock(hero: String) -> bool:
	if unlocked(hero) or not heroes_open() or not pay(HERO_PRICE[hero]):
		return false
	section("heroes")[hero] = true
	save()
	return true


## What the hero can set out with: the own weapon, the gifts (each for one run, the newest
## first) and the forged ones, the best first. Choosing one never takes another away.
static func start_weapons(hero: String) -> Array:
	var order := ["legend", "epic", "rare", "common"]
	var forged: Array = section("blueprints").keys().filter(func(id: String) -> bool:
		return Data.weapons.has(id) and section("blueprints")[id])
	forged.sort_custom(func(a: String, b: String) -> bool: return order.find(Data.weapons[a]["rarity"]) < order.find(Data.weapons[b]["rarity"]))
	var list := [Data.heroes[hero]["weapon"]]
	var held := gifts().duplicate()
	held.reverse()
	for id: String in held + forged:
		if Data.weapons.has(id) and not list.has(id):
			list.append(id)
	return list


## Weapons given for one run each: they wait here until a run is begun with them.
static func gifts() -> Array:
	if not data().has("gifts"):
		# An older save knew only of the last one, by the choice of it.
		var last: String = data().get("next_weapon", "")
		var own := Data.heroes.values().any(func(row: Dictionary) -> bool: return row["weapon"] == last)
		data()["gifts"] = [last] if Data.weapons.has(last) and not own and not section("blueprints").get(last, false) else []
	return data()["gifts"]


## Lasts for one run only: not the hero's own weapon and not a forged one.
static func is_gift(hero: String, id: String) -> bool:
	return gifts().has(id) and id != Data.heroes[hero]["weapon"] and not section("blueprints").get(id, false)


static func gift(id: String) -> void:
	discover("weapons", id)
	gifts().append(id)
	data()["next_weapon"] = id


static func choose_weapon(hero: String, id: String) -> bool:
	if not start_weapons(hero).has(id):
		return false
	data()["next_weapon"] = id
	# After a gift is spent the choice goes back to the last lasting weapon.
	if not is_gift(hero, id):
		data()["usual_weapon"] = id
	save()
	return true


static func start_weapon(hero: String) -> String:
	var list := start_weapons(hero)
	for key: String in ["next_weapon", "usual_weapon"]:
		if list.has(data().get(key, "")):
			return data()[key]
	return list[0]


## A run has begun with the chosen weapon: a gift is used up by that.
static func spend_gift(hero: String) -> void:
	var id := start_weapon(hero)
	if not is_gift(hero, id):
		return
	gifts().erase(id)
	if not gifts().has(id):
		data().erase("next_weapon")
	save()