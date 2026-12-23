extends RefCounted
## A strong gift with a price that stays for the run. Taken only by choice, at
## the shrine that offers it.

## id -> [name, the gift, the price, sprite]
const ALL := {
	"glass": ["Glass blade", "+35% damage", "-30% max HP", "ic-curse-01"],
	"frenzy": ["Frenzy", "attack 30% faster", "attacks cost 50% more", "ic-curse-02"],
	"gold": ["Cursed gold", "+80% coins", "healing is halved", "ic-curse-03"],
	"leech": ["Leech", "damage heals you", "-35% max HP", "ic-curse-04"],
	"heavy": ["Stone weight", "+40% max HP", "dash recharges 60% slower", "ic-curse-05"],
}


static func words(id: String) -> String:
	return "%s: %s, %s" % [ALL[id][0], ALL[id][1], ALL[id][2]]


## One not yet carried; "" when the hero has them all.
static func pick(held: Array, seed_value: int) -> String:
	var pool: Array = ALL.keys().filter(func(id: String) -> bool: return not id in held)
	return "" if pool.is_empty() else pool[absi(seed_value) % pool.size()]


static func apply(run: Node, id: String) -> void:
	var hero: Node = run.hero()
	run.curses.append(id)
	match id:
		"glass":
			run.damage_bonus *= 1.35
			hero.max_hp = roundf(hero.max_hp * 0.7)
		"frenzy":
			hero.rate_bonus += 0.3
			hero.energy_scale *= 1.5
		"gold":
			hero.greed += 0.8
			hero.heal_scale *= 0.5
		"leech":
			hero.lifesteal += 0.05
			hero.max_hp = roundf(hero.max_hp * 0.65)
		"heavy":
			hero.max_hp = roundf(hero.max_hp * 1.4)
			hero.dash_scale *= 1.6
	hero.hp = minf(hero.hp, hero.max_hp)
