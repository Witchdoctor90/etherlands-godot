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

## The elements that leave a mark and can meet another.
const REACTIVE: Array[String] = ["water", "ice", "storm", "fire", "poison", "nature", "earth", "air"]
## Every element's colour, for the marks on weapons and enemies.
const ELEMENT_COLORS := {"water": Color("5a9cff"), "ice": Color("aef4ff"), "storm": Color("c78bff"), "fire": Color("ff7a2f"),
	"nature": Color("7ddf64"), "poison": Color("b6e04a"), "void": Color("9b6bff"), "arcane": Color("ff6fd0"), "holy": Color("ffe9a0"),
	"blood": Color("ff4a5c"), "shadow": Color("8f86b8"), "earth": Color("d9a05b"), "plasma": Color("6ff5d0"), "air": Color("d9f2ea")}
## What an element without reactions does to an enemy.
const STATUS_WORDS := {"poison": "poisons", "slow": "slows", "bleed": "makes bleed", "stun": "stuns", "burn": "sets on fire", "shock": "shocks"}
## The same words for the elements whose effect is not a status.
const ELEMENT_WORDS := {"water": "splashes around", "air": "spreads elements", "void": "rifts pull and burst", "arcane": "third hit detonates",
	"holy": "smites and heals", "blood": "kills burst and heal", "shadow": "reaps the weak", "plasma": "chains through three"}
## Both orders of a pair give the same reaction.
const PAIRS := {"ice+water": "freeze", "storm+water": "current", "fire+storm": "overload", "fire+ice": "melt",
	"fire+water": "steam", "fire+poison": "toxic", "ice+storm": "superconduct", "nature+water": "seed",
	"earth+fire": "crystal", "earth+ice": "crystal", "earth+storm": "crystal", "earth+water": "crystal",
	"air+water": "swirl", "air+ice": "swirl", "air+storm": "swirl", "air+fire": "swirl", "air+poison": "swirl", "air+nature": "swirl", "air+earth": "swirl"}
const NAMES := {"freeze": "FROZEN", "current": "CURRENT", "overload": "OVERLOAD", "melt": "MELT",
	"steam": "STEAM", "toxic": "TOXIC BLAST", "superconduct": "CONDUCT", "seed": "SEED", "crystal": "CRYSTAL", "shatter": "SHATTER", "swirl": "SWIRL"}
const TINTS := {"freeze": Color("aef4ff"), "current": Color("c78bff"), "overload": Color("ff5c6c"), "melt": Color("ffb03a"),
	"steam": Color("e8eef8"), "toxic": Color("b6e04a"), "superconduct": Color("8fd0ff"), "seed": Color("7ddf64"), "crystal": Color("ffd27a"), "shatter": Color("ffffff"), "swirl": Color("c9ffe5")}
## Frozen enemies break under a weapon with at least this knockback.
const HEAVY_KNOCK := 5.0
const SHATTER := 2.5
const STEAM := 1.5
const STEAM_REACH := 32.0
## The poison blast grows with every stack it spends.
const TOXIC := 0.6
const TOXIC_STACK := 0.3
const BLAST_REACH := 36.0
const SEED_TIME := 2.0
const SEED := 2.0
## The crystal shields the hero for a moment, and not again for a while.
const CRYSTAL_SHIELD := 2.0
const CRYSTAL_WAIT := 6.0
## Swirl: air carries the other element to everyone around.
const SWIRL := 0.6
const SWIRL_REACH := 46.0
## What a carried element leaves on those it reaches.
const SWIRL_STATUS := {"fire": "burn", "poison": "poison", "water": "wet", "ice": "slow"}
## A hit of a water weapon splashes: everyone this close takes a share and gets wet.
const SPLASH_RADIUS := 28.0
const SPLASH := 0.5
## The elements without a partner act alone, each with a trick of its own.
## Holy: a pillar of light now and then, hurting those around and mending the hero.
const HOLY_CHANCE := 0.2
const SMITE := 1.5
const SMITE_REACH := 30.0
const SMITE_HEAL := 2.0
## Shadow: harder on the wounded, and the weakest die outright.
const SHADOW_BELOW := 0.45
const SHADOW := 1.4
const REAP_BELOW := 0.25
## Arcane: harder on the strong; every third hit sets off the runes it left.
const ARCANE := 1.2
const RUNES := 3
const RUNE_BURST := 1.5
const RUNE_REACH := 42.0
## Plasma: an arc leaps on from foe to foe.
const PLASMA := 0.5
const PLASMA_JUMPS := 3
const PLASMA_REACH := 70.0
## Void: a rift gathers part of what is dealt, then pulls in those around and bursts.
const RIFT_TIME := 0.7
const RIFT_SHARE := 0.8
const RIFT_REACH := 48.0
## Blood: whoever dies to it bursts over the others and feeds the hero.
const GORE := 1.2
const GORE_REACH := 44.0
const GORE_HEAL := 2.0
## Abilities and zones name only a status; this is the element it stands for.
const OF_STATUS := {"burn": "fire", "freeze": "ice", "shock": "storm", "wet": "water"}


## The elements each effect of the pack is already painted for; the others get it repainted.
const NATIVE := {"fx-meteor-fall": ["fire"], "fx-strike-bolt": ["fire"], "fx-strike-light": ["water", "ice"], "fx-spikes": ["earth"],
	"fx-beam-seg": ["water", "ice", ""], "fx-rain-drop": ["water", "ice"], "fx-rain-splash": ["water", "ice"], "fx-pulsar": ["void", "arcane"],
	"fx-satellite": ["void", "arcane"], "fx-wave-cone": [], "fx-ring-wave": []}
const TINT := preload("res://shaders/tint.gdshader")

static var _paints := {}


## Repaints a picture of an effect for an element, unless it already looks the part.
static func paint(node: CanvasItem, sprite: String, element: String) -> void:
	if element in NATIVE.get(sprite, []) or not ELEMENT_COLORS.has(element):
		return
	if not _paints.has(element):
		var material := ShaderMaterial.new()
		material.shader = TINT
		material.set_shader_parameter("tint", ELEMENT_COLORS[element])
		_paints[element] = material
	node.material = _paints[element]


static func reacts(element: String) -> bool:
	return element in REACTIVE


static func pair(first: String, second: String) -> String:
	if first == "" or second == "":
		return ""
	var both := [first, second]
	both.sort()
	return PAIRS.get("%s+%s" % both, "")


## The length of the push for a weapon's knockback of 0 to 10; an enemy moves at 90 times it.
static func force(knock: float) -> float:
	return (20.0 + 22.0 * knock) / 90.0 if knock > 0 else 0.0
