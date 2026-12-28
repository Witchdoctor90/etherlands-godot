extends RefCounted
## The music. Most tracks are seamless loops of whole squares (four bars of four beats),
## cut at their own tempo to open on the tonic. The elven hymns are whole songs with long
## openings: they are kept for wondrous places and always start from the very beginning.

const BEATS_PER_SQUARE := 16

const TRACKS := {
	"anvil": {"bpm": 91.97, "squares": 12},
	"boss2": {"bpm": 92.934, "squares": 12},
	"breaks": {"bpm": 87.994, "squares": 8},
	"chip": {"bpm": 87.926, "squares": 11},
	"creeping": {"bpm": 87.994, "squares": 8},
	"doom": {"bpm": 88.0, "squares": 12},
	"final": {"bpm": 89.163, "squares": 10},
	"gameover": {"bpm": 87.805, "squares": 6},
	"glitch": {"bpm": 87.495, "squares": 12},
	"pulse": {"bpm": 91.087, "squares": 13},
	"riff": {"bpm": 87.988, "squares": 12},
	"unresolved": {"bpm": 86.944, "squares": 8},
	"victory": {"bpm": 86.463, "squares": 11},
	# Hymns; "first" is where the first bar line falls.
	"desert": {"bpm": 87.001, "first": 5.958},
	"elve": {"bpm": 86.994, "first": 0.192},
	"hymn": {"bpm": 87.459, "first": 1.052},
	"ilya": {"bpm": 87.001, "first": 9.809},
}

## The track of the menus and the hall: a whole song that dies away and begins again.
const MENU := "elve"
## The quiet of the dungeon: each floor of a run takes the next.
const CALM: Array[String] = ["unresolved", "creeping"]
## The fighting track of a biome.
const FIGHT := {"cave": "pulse", "dungeon": "pulse", "garden": "pulse", "fungal": "pulse",
	"swamp": "pulse", "ice": "pulse", "sunken": "pulse", "mines": "anvil", "lava": "anvil",
	"desert": "anvil", "hoard": "anvil", "graveyard": "glitch", "library": "glitch",
	"tech": "glitch", "void": "glitch"}
## Where a crowd or an elite takes the darker riff instead of the chip track.
const RIFF: Array[String] = ["mines", "lava", "graveyard", "void", "hoard", "desert"]
## Floor bosses take these in turn.
const BOSS: Array[String] = ["doom", "breaks"]
## The hymn of each wondrous place: the mystic, the oracle and the secret, the altar, and
## the way onto the last floor.
const HYMNS := {"mystic": "elve", "lost": "ilya", "altar": "desert", "summit": "hymn"}


static func pick(mood: String, biome := "", turn := 0) -> String:
	if HYMNS.has(mood):
		return HYMNS[mood]
	match mood:
		"menu":
			return MENU
		"fight":
			return FIGHT.get(biome, "pulse")
		"heavy":
			return "riff" if biome in RIFF else "chip"
		"boss":
			return BOSS[posmod(turn, BOSS.size())]
		"rage":
			return "boss2"
		"final":
			return "final"
		"victory":
			return "victory"
		"defeat":
			return "gameover"
	return CALM[posmod(turn, CALM.size())]


static func is_hymn(track: String) -> bool:
	return TRACKS[track].has("first")


static func bar_length(track: String) -> float:
	return 240.0 / TRACKS[track]["bpm"]


static func square_length(track: String) -> float:
	return bar_length(track) * 4.0
