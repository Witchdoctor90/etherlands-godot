extends RefCounted
## Buffs offered one of three, after a floor boss and at a sacrificial altar; each is
## taken once a run. The last number is the rarity: 2 rare, 3 epic, 4 legendary.

## id -> [name, what it does, sprite, rarity slot]
const ALL := {
	"twin": ["Twin shot", "Guns fire one more shot", "gun-shotgun", 4],
	"ricochet": ["Ricochet", "Shots bounce off walls twice", "gun-crossbow", 3],
	"fire": ["Fire rounds", "Hits may set foes ablaze", "gun-rocket", 3],
	"siphon": ["Siphon", "Attacks cost half energy", "ic-potion-en", 3],
	"skin": ["Stone skin", "+24 max HP and a full heal", "it-eq-04", 2],
	"haste": ["Quick hands", "Attack 25% faster", "it-eq-16", 2],
	"vampire": ["Vampire", "Heal from the damage you deal", "it-eq-12", 4],
	"fury": ["Fury", "+25% damage", "it-eq-10", 4],
	"pierce": ["Piercing rounds", "Shots go through one more foe", "gun-new-05", 2],
	"pointblank": ["Point blank", "+35% damage up close", "gun-new-04", 2],
	"lasting": ["Lasting mark", "Element marks stay twice as long", "it-eq-06", 2],
	"catalyst": ["Catalyst", "Reactions hit 40% harder", "it-eq-08", 3],
	"static": ["Static dash", "Your dash shocks all it crosses", "it-eq-14", 3],
	"wind": ["Second wind", "Dash recharges 30% sooner", "it-eq-02", 2],
	"scavenger": ["Scavenger", "Foes drop energy twice as often", "it-orb-blue", 2],
}


static func apply(run: Node, id: String) -> void:
	var hero: Node = run._hero
	run.boons.append(id)
	match id:
		"siphon":
			hero.energy_scale = 0.5
		"skin":
			hero.max_hp += 24
			hero.heal(hero.max_hp)
		"haste":
			hero.rate_bonus += 0.25
		"vampire":
			hero.lifesteal += 0.04
		"fury":
			run.damage_bonus *= 1.25
		"wind":
			hero.dash_scale = 0.7
