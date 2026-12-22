extends RefCounted
## Two elements on one enemy set off a reaction. The first waits as a mark, the second spends it.

const AURA_TIME := 5.0
## One enemy reacts no more often than this.
const COOLDOWN := 1.0
const MELT := 1.75
## Share of the hit that the current and the overload deal to each enemy caught.
const CURRENT := 0.6
const CURRENT_REACH := 90.0
const OVERLOAD := 0.75
const OVERLOAD_REACH := 40.0

## The elements that take part, with the colour of their mark.
const COLORS := {"water": Color("2c76ec"), "ice": Color("aef4ff"), "storm": Color("c78bff"), "fire": Color("ff7a2f")}
## Every element's colour, for the mark on a weapon; the four above also react.
const ELEMENT_COLORS := {"water": Color("5a9cff"), "ice": Color("aef4ff"), "storm": Color("c78bff"), "fire": Color("ff7a2f"),
	"nature": Color("7ddf64"), "poison": Color("b6e04a"), "void": Color("9b6bff"), "arcane": Color("ff6fd0"), "holy": Color("ffe9a0"),
	"blood": Color("ff4a5c"), "shadow": Color("8f86b8"), "earth": Color("d9a05b"), "plasma": Color("6ff5d0")}
## What an element without reactions does to an enemy.
const STATUS_WORDS := {"poison": "poisons", "slow": "slows", "bleed": "makes bleed", "stun": "stuns", "burn": "sets on fire", "shock": "shocks"}
## Both orders of a pair give the same reaction.
const PAIRS := {"ice+water": "freeze", "storm+water": "current", "fire+storm": "overload", "fire+ice": "melt"}
const NAMES := {"freeze": "FROZEN", "current": "CURRENT", "overload": "OVERLOAD", "melt": "MELT"}
const TINTS := {"freeze": Color("aef4ff"), "current": Color("c78bff"), "overload": Color("ff5c6c"), "melt": Color("ffb03a")}
## Abilities and zones name only a status; this is the element it stands for.
const OF_STATUS := {"burn": "fire", "freeze": "ice", "shock": "storm", "wet": "water"}


static func reacts(element: String) -> bool:
	return COLORS.has(element)


static func pair(first: String, second: String) -> String:
	if first == "" or second == "":
		return ""
	var both := [first, second]
	both.sort()
	return PAIRS.get("%s+%s" % both, "")


## The reactions an element takes part in, as [other element, reaction] pairs.
static func partners(element: String) -> Array:
	var result := []
	for key: String in PAIRS:
		var both := key.split("+")
		if element in both:
			result.append([both[0] if both[1] == element else both[1], PAIRS[key]])
	return result


## The length of the push for a weapon's knockback of 0 to 10; an enemy moves at 90 times it.
static func force(knock: float) -> float:
	return (20.0 + 22.0 * knock) / 90.0 if knock > 0 else 0.0
