extends RefCounted
## The townsfolk who can be found locked up, and what each does once freed.

## Off every price of the merchant.
const DISCOUNT := 0.3
## Health given back at each new place.
const MEND := 25.0

const ALL := {
	"merchant": {"title": "CHAINED MERCHANT", "plea": "Free me and any merchant you meet will charge 30% less.",
		"thanks": "Merchant freed: prices down", "portrait": "por-folk-merchant", "sprite": "npc-merchant-idle"},
	"smith": {"title": "CHAINED SMITH", "plea": "Free me and I will temper your weapon for nothing.",
		"thanks": "Smith freed: weapon +1", "portrait": "por-folk-smith", "sprite": "npc-smith-idle"},
	"alchemist": {"title": "CHAINED ALCHEMIST", "plea": "Free me and I will mend 25 HP at every new place.",
		"thanks": "Alchemist freed: heals each new place", "portrait": "por-folk-alch", "sprite": "npc-alch-idle"},
}


static func waiting(freed: Array) -> Array:
	return ALL.keys().filter(func(who: String) -> bool: return not who in freed)
