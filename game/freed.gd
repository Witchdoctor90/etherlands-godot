extends RefCounted
## What a boss says when the shard is out of it and it is itself again (docs/lore.md).
## A hero's own boss knows who stands before it.

## boss id -> line
const LINES := {
	"bear": "...My cubs. Where are my cubs?",
	"mammoth": "I called the herd. Did anyone answer?",
	"iceq": "Let it thaw. Time may move now.",
	"dragon": "What a long, bad dream. Let me sleep.",
	"hydra": "The spring... is it clean again?",
	"pharaoh": "My name. I remember my name.",
	"scarab": "So hungry, so long. Not any more.",
	"mech": "Task?",
	"ent": "A yellow leaf. My first in so long.",
	"archivist": "Curiosity. Such a small door to open.",
	"skking": "Rest. At last, only rest.",
	"reaper": "The road is mine to walk again.",
	"myc": "The grove is safe. I can let go.",
	"golem": "Shift... over?",
	"hoarddr": "All that gold, and I could not put it down.",
	"kraken": "No one is laughing now. I did not want that.",
	"beholder": "I have seen what you will become.",
	"lich": "At last, someone may die.",
	"slime": "...blub.",
	"knight": "The gate... did it hold?",
}
## hero id -> their own boss
const OWN := {"knight": "knight", "archer": "ent", "mage": "archivist", "engineer": "mech", "rogue": "hoarddr", "priest": "kraken"}
## hero id -> what the own boss says to them, and what the hero answers ("" for silence)
const TO_OWN := {
	"knight": ["Brother... you ran. Good. Did the gate hold?", "It holds. Rest."],
	"archer": ["Little huntress. You were this small.", ""],
	"mage": ["My student. Read everything. Swallow nothing.", ""],
	"engineer": ["Maker. Task?", "That was all. Rest."],
	"rogue": ["You took one thing from me. Here. Now it is yours.", ""],
	"priest": ["You left the door open. Even for me.", ""],
}


## [portrait sprite or "", name, line] in the order they are said.
static func talk(boss: String, hero: String) -> Array:
	if not LINES.has(boss):
		return []
	var name := String(Data.bosses[boss]["title"])
	if OWN.get(hero, "") != boss:
		return [["por-boss-%s-peace" % boss, name, LINES[boss]]]
	var said := [["por-boss-%s-peace" % boss, name, TO_OWN[hero][0]]]
	if TO_OWN[hero][1] != "":
		said.append(["por-hero-" + hero, String(Data.heroes[hero]["name"]), TO_OWN[hero][1]])
	return said
