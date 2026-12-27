extends RefCounted
## What a boss says when the shard is out of it and it is itself again (docs/lore.md).
## A hero's own boss knows who stands before it.

## boss id -> [what the shard did to it, its farewell]. The first is told once, the farewell every time.
const LINES := {
	"bear": ["The shard fell among my cubs. I swallowed it so that it would never reach them.",
		"I guarded them from everything, except from me. Listen... they are calling."],
	"mammoth": ["I took the shard for its warmth, to lead my herd through the endless winter.",
		"I became the storm that buried them. Carry the warmth further than I could."],
	"iceq": ["When I lost the one I loved, I made time stand still. My whole kingdom froze.",
		"Let it thaw. Grief is lighter than a winter without end."],
	"dragon": ["I warmed the forge of the guardians. The shard found me while I slept.",
		"So many fires in one bad dream. Keep the forge warm. Now let me sleep."],
	"hydra": ["I drank the poison so that the spring would live. The shard gave it many mouths.",
		"One head is left, and it is mine. Look... the water is clear again."],
	"pharaoh": ["I feared that the world would forget me. The shard let me live forever.",
		"I lived so long that I forgot my own name. Now I remember it. That is enough."],
	"scarab": ["I was a beetle in a tomb. I ate one crumb of the Heart, and hunger never left me.",
		"I would have eaten the sun. Now the sand is warm, and I am small again."],
	"mech": ["Shard installed, so that the machine would never stop. Machine could not stop.",
		"Last order complete. Thank you, hero. Shutting down."],
	"ent": ["Monsters burned my forest. I took the shard, and my roots choked what they saved.",
		"A yellow leaf. My first autumn in an age. Plant something where I fall."],
	"archivist": ["They brought me the shard. I wrote about it until it began to write about me.",
		"Curiosity. Such a small door, and such a dark room. Close the book, hero."],
	"skking": ["I was a soul without rest. The shard promised me peace and gave me a crown.",
		"The crown is off. So this is silence. How long I fought for it."],
	"reaper": ["I was cursed to lead the dead. I thought that the shard would set me free.",
		"It only gave me a worse master. My road is mine again. Yours is not over."],
	"myc": ["The grove was dying. I took the shard and became one with every root in it.",
		"I kept it alive by letting nothing leave. It is safe now. I can let go."],
	"golem": ["Order: protect the miners. The shard said: a sealed mine never falls.",
		"I held up the mountain and let no one out. Is my shift... over?"],
	"hoarddr": ["I kept relics of the world before the break. One touch of the shard, and I hid them.",
		"All that gold, and I could not put it down. Remember that world for me."],
	"kraken": ["They mocked me for how I was born. With the shard no one would dare again.",
		"No one is laughing now. No one is left to. I did not want that."],
	"beholder": ["I was a stargazer. I asked the shard to show me everything as it truly is.",
		"I have seen what you will become. Let me close this eye before it comes true."],
	"lich": ["I was a healer. I took the shard so that no one would ever have to die.",
		"And no one could. That was the horror of it. At last, someone may."],
	"slime": ["Smallest in the sewers. Everyone stepped on me. The shard said: be big.",
		"Big was lonely. ...Blub."],
	"knight": ["I told my brother to run. I took the shard and held the gate alone.",
		"I am still holding it. Tell me... did it hold?"],
}
## hero id -> their own boss
const OWN := {"knight": "knight", "archer": "ent", "mage": "archivist", "engineer": "mech", "rogue": "hoarddr", "priest": "kraken"}
## hero id -> what the own boss tells them once, what it says every time, and the answer ("" for silence)
const TO_OWN := {
	"knight": ["I told you to run, brother. You stayed. So I took the shard, to hold the gate for you.",
		"I am still holding it. Tell me... did it hold?", "It held, brother. Rest now."],
	"archer": ["Little huntress. You slept in my branches when you were this small.",
		"I burned to save your home, and I became its end. Forgive an old tree.", ""],
	"mage": ["My best student. The shard is not knowledge. It is hunger that learned to speak.",
		"I told you: read everything. I should have told you: swallow nothing.", ""],
	"engineer": ["Maker. You gave me the shard so that I would never stop. I never stopped.",
		"Maker... what is my task?", "That was all of it. You did well. Rest."],
	"rogue": ["Little thief. I chased the shard you stole, and it closed my claws forever.",
		"Here, one coin. Not stolen. Given. Now it is yours.", ""],
	"priest": ["My own people shut their doors on me. The shard made me strong, and I broke them.",
		"You left your door open. Even for me. Never close it, priest.", ""],
}


## [portrait sprite or "", name, line] in the order they are said. "known": this hero has heard the long story.
static func talk(boss: String, hero: String, known := false) -> Array:
	if not LINES.has(boss):
		return []
	var own: bool = OWN.get(hero, "") == boss
	var words: Array = TO_OWN[hero] if own else LINES[boss]
	var face := ["por-boss-%s-peace" % boss, String(Data.bosses[boss]["title"])]
	var said := []
	if not known:
		said.append(face + [words[0]])
	said.append(face + [words[1]])
	if own and words[2] != "":
		said.append(["por-hero-" + hero, String(Data.heroes[hero]["name"]), words[2]])
	return said


## Under what name the long story is remembered: a hero's own boss has another one for them.
static func story(boss: String, hero: String) -> String:
	return boss + "/" + hero if OWN.get(hero, "") == boss else boss
