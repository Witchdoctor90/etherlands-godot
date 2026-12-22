extends RefCounted
## The strong buffs offered one of three after a floor boss; each can be taken once a run.

## id -> [name, what it does, sprite, rarity slot]
const ALL := {
	"twin": ["Twin shot", "Guns fire one more shot", "gun-shotgun", 4],
	"ricochet": ["Ricochet", "Shots bounce off walls twice", "gun-crossbow", 3],
	"fire": ["Fire rounds", "Hits may set foes ablaze", "gun-rocket", 3],
	"siphon": ["Siphon", "Attacks cost half energy", "ic-potion-en", 3],
	"skin": ["Stone skin", "+40 max HP and a full heal", "it-eq-04", 2],
	"haste": ["Quick hands", "Attack 25% faster", "it-eq-16", 2],
	"vampire": ["Vampire", "Heal from the damage you deal", "it-eq-12", 4],
	"fury": ["Fury", "+25% damage", "it-eq-10", 4],
}


static func apply(run: Node, id: String) -> void:
	var hero: Node = run._hero
	run.boons.append(id)
	match id:
		"siphon":
			hero.energy_scale = 0.5
		"skin":
			hero.max_hp += 40
			hero.heal(hero.max_hp)
		"haste":
			hero.rate_bonus += 0.25
		"vampire":
			hero.lifesteal += 0.04
		"fury":
			run.damage_bonus *= 1.25
