#!/usr/bin/env python3
"""50 hours of play on paper: when is what bought? Run: python3 tools/economy.py

The run model is measured on the play bot (a full win: 40 fight rooms, 5 mini-bosses,
5 bosses, about 25 minutes of a person). Win rates and death depth are assumptions."""
import random

ROOM = {"fight": 5, "mini": 12, "boss": 30}         # game/altar.gd
ALTAR = [150, 250, 400, 650, 1000] * 8               # game/altar.gd
HEROES = [1200, 2500, 4500, 7000, 10000]              # game/meta.gd
MASTERY = [300, 500, 800, 1200, 1700] * 6            # game/talents.gd
RUN_MINUTES = 25.0
FULL = 40 * ROOM["fight"] + 5 * ROOM["mini"] + 5 * ROOM["boss"]


def play(seed):
    r = random.Random(seed)
    shop = sorted(ALTAR + HEROES + MASTERY)          # the cheapest thing first
    total, hours, essence, level, bought, first_win, first_buy = sum(shop), 0.0, 0, 0, 0, None, None
    cleared = -1
    marks = {}
    while hours < 80 and shop:
        # The chance to finish grows with hours and power and falls on a fresh level.
        skill = min(0.75, hours / 22.0 + 0.25 * bought / total) - (0.15 if level > cleared else 0)
        won = r.random() < max(0.0, skill)
        share = 1.0 if won else min(0.9, max(0.08, r.gauss(0.2 + hours / 25.0, 0.15)))
        hours += RUN_MINUTES * share / 60.0
        earned = FULL * share * (1 + 0.1 * level)
        earned *= 1.10                               # quests and login, about a tenth
        if won:
            first_win = first_win or hours
            if level > cleared:
                earned += 150 + 100 * level
                cleared = level
                level = min(10, level + 1)
        essence += int(earned)
        while shop and essence >= shop[0]:
            price = shop.pop(0)
            essence -= price
            bought += price
            first_buy = first_buy or hours
        for h in (1, 5, 10, 20, 30, 40):
            if hours >= h and h not in marks:
                marks[h] = (round(100 * bought / total), max(cleared, 0))
    return first_buy, first_win, hours if not shop else None, marks, total


runs = [play(i) for i in range(400)]
mid = lambda xs: sorted(xs)[len(xs) // 2]
print("price of everything:", runs[0][4])
print("first purchase, min:", round(mid([x[0] for x in runs]) * 60))
print("first victory, h:", round(mid([x[1] for x in runs]), 1))
print("all bought, h:", round(mid([x[2] or 80 for x in runs]), 1))
for h in (1, 5, 10, 20, 30, 40):
    have = [x[3][h] for x in runs if h in x[3]]
    if have:
        print("hour %2d: %3d%% bought, difficulty cleared %d" % (h, mid([a[0] for a in have]), mid([a[1] for a in have])))
