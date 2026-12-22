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
	"pierce": ["Piercing rounds", "Shots go through one more foe", "it-rel-fang", 2],
	"pointblank": ["Point blank", "+35% damage up close", "it-misc-bomb", 2],
	"lasting": ["Lasting mark", "Element marks stay twice as long", "it-rel-hourglass", 2],
	"catalyst": ["Catalyst", "Reactions hit 40% harder", "it-pot-11", 3],
	"static": ["Static dash", "Your dash shocks all it crosses", "it-misc-battery", 3],
	"wind": ["Second wind", "Dash recharges 30% sooner", "it-rel-feather", 2],
	"scavenger": ["Scavenger", "Foes drop energy twice as often", "it-orb-blue", 2],
	"longshot": ["Long shot", "Up to +40% damage from afar", "it-rel-eye", 2],
	"splinters": ["Splinters", "A killing shot splits in three", "it-misc-gear", 3],
	"overflow": ["Overflow", "Reactions give back 3 energy", "it-pot-04", 2],
	"ember": ["Ember trail", "Your dash leaves fire behind", "it-rel-flame", 3],
	"ambush": ["Ambush", "+30% damage after a dash", "it-rel-tooth", 2],
	"parry": ["Parry master", "Swings cut two more shots", "it-eq-18", 2],
	"finisher": ["Finisher", "Third combo hit +50% damage", "it-eq-17", 3],
	"contagion": ["Contagion", "Reactions mark foes nearby", "it-food-mushroom", 3],
	"frostbite": ["Frostbite", "Frozen foes take +50%", "it-scroll-2", 3],
	"return": ["Return to sender", "Cut shots fly back at foes", "it-rel-mirror", 4],
	"widearc": ["Wide arc", "Swings reach wider and farther", "it-rel-wing", 2],
	"aegis": ["Aegis", "Blocks one hit in every room", "it-eq-20", 4],
	"thorns": ["Thorns", "Hitting you bursts around", "it-rel-skullc", 2],
	"laststand": ["Last stand", "+40% damage below 30% HP", "it-rel-heartc", 3],
	"goldrush": ["Gold rush", "+50% coins from all you find", "it-stack-gold", 2],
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
		"aegis":
			hero.aegis = true
		"goldrush":
			hero.greed += 0.5
		"wind":
			hero.dash_scale = 0.7
