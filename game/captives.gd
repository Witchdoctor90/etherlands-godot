extends RefCounted
## Those who can be found locked up. Each pays for the freedom once and goes away.
## The merchant and the alchemist owe a favour until their next stall; the others pay on the spot.

## Off every price of the next stall of whoever was freed.
const DISCOUNT := 0.3

const ALL := {
	"merchant": {"title": "CHAINED MERCHANT", "plea": "Free me, and everything in my next shop is 30% off.",
		"thanks": "Next shop: 30% off", "portrait": "por-folk-merchant", "sprite": "npc-merchant-idle"},
	"smith": {"title": "CHAINED SMITH", "plea": "Free me, and I will upgrade your weapon right here, for nothing.",
		"thanks": "Weapon upgraded: +15% damage", "portrait": "por-folk-smith", "sprite": "npc-smith-idle"},
	"alchemist": {"title": "CHAINED ALCHEMIST", "plea": "Free me. I will open on the next floor, 30% off for you.",
		"thanks": "Potions on the next floor: 30% off", "portrait": "por-folk-alch", "sprite": "npc-alch-idle"},
	"scout": {"title": "CHAINED SCOUT", "plea": "Free me, and I will show you every room here. Take my key too.",
		"thanks": "Map revealed, +1 key", "portrait": "por-folk-captive", "sprite": "npc-captive-idle"},
}


## Who can be met: nobody who still owes a favour, and no one whose stall cannot come any more.
static func waiting(favours: Array, last_floor := false) -> Array:
	return ALL.keys().filter(func(who: String) -> bool: return not who in favours and not (last_floor and who == "alchemist"))
