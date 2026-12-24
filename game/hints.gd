extends RefCounted
## The first ten minutes: one short line at the moment a thing matters, each once ever.

const Meta := preload("res://game/meta.gd")
const SHOWN_FOR := 5.0
const PAUSE := 1.5

## In the order they win when two are due at once.
const TEXT := {
	"move": "Drag on the left to move. Aiming is automatic.",
	"attack": "Hold the attack button. Keep moving!",
	"dash": "Dash through bullets: nothing hits you mid-dash.",
	"action": "The ! button opens chests and picks things up.",
	"energy": "Out of energy you only shove. Blue orbs refill it.",
	"ability": "Your ability is ready. Use it in a crowd.",
	"swap": "Two weapons: tap the weapon key to swap.",
	"boss": "A great attack shields a boss. Strike when the bubble is gone.",
	"essence": "Essence is yours even if you fall. Spend it at the Altar.",
}

var line := ""
var _left := 0.0
var _rest := 0.0


## Shows the first due hint not yet seen; `due` holds the ids whose moment has come.
func step(delta: float, due: Array) -> void:
	if line != "":
		_left -= delta
		if _left <= 0:
			line = ""
			_rest = PAUSE
		return
	_rest -= delta
	if _rest > 0:
		return
	var seen := Meta.section("hints")
	for id: String in TEXT:
		if id in due and not seen.has(id):
			seen[id] = true
			Meta.save()
			line = TEXT[id]
			_left = SHOWN_FOR
			return
