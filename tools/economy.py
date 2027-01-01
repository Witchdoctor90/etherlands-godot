#!/usr/bin/env python3
"""The two parts of the road on paper: until the altar is full and every hero is open, and after.
Run: python3 tools/economy.py

A full win is 40 fight rooms, 5 mini-bosses, 5 bosses, the Heart, about 28 minutes of a person; the first
comes near the ninth run. Win rates and depths are assumptions, prices are those of the game."""
import random

ALTAR = [100, 200, 350, 600, 1000] * 9               # game/altar.gd
HEROES = [1200, 2500, 4500, 7000, 10000]              # game/meta.gd
MASTERY = [300, 500, 800, 1200, 1700] * 6            # game/talents.gd
FULL, HEART = 40 * 8 + 5 * 20 + 5 * 40, 80           # game/altar.gd
DEEP_COST, DEEP_STEP, LAP_LEVELS = 1000, 100, 3      # game/altar.gd
DAILY = 70                                            # quests, login and pass, a day of 45 minutes


def play(seed, more):
    r = random.Random(seed)
    shop, hours, essence, cleared, level, spent, n = sorted(ALTAR), 0.0, 0, -1, 0, 0, 0
    total = sum(ALTAR + HEROES)
    first = None
    while shop or cleared < 0:
        n += 1
        if cleared < 0:
            share = min(.95, max(.08, r.gauss(.15 + .075 * n, .12)))
            won = n >= 7 and r.random() < (n - 5) * .09
        else:
            won = r.random() < max(.25, min(.7, .3 + .5 * spent / total - .02 * level))
            share = max(.1, r.gauss(.6, .2))
        share = 1 if won else min(1, share)
        hours += 28 * share / 60
        earned = (FULL * share + (HEART if won else 0)) * (1 + .1 * level) * more
        if won and level > cleared:
            earned += 150 + 100 * level
            cleared, level = level, min(9, level + 1)
        if cleared >= 0 and first is None:
            first = hours
            shop = sorted(shop + HEROES)
        essence += earned + DAILY * 28 * share / 45
        while shop and essence >= shop[0]:
            essence -= shop[0]
            spent += shop.pop(0)
    # The endless part: two rounds of five floors a run, mastery first, then ranks of the Deep.
    story, left, ranks, marks = hours, sum(MASTERY), 0, {}
    while hours < story + 60:
        hours += 56 / 60
        essence += FULL * (1 + 1 + .1 * LAP_LEVELS) * more + DAILY * 56 / 45
        paid = min(left, essence)
        left, essence = left - paid, essence - paid
        while left == 0 and essence >= DEEP_COST + DEEP_STEP * ranks:
            essence -= DEEP_COST + DEEP_STEP * ranks
            ranks += 1
        for h in (20, 40, 60):
            if hours - story >= h:
                marks.setdefault(h, ranks)
    return first, story, marks


mid = lambda xs: sorted(xs)[len(xs) // 2]
for name, more in (("plain", 1), ("with +25%", 1.25)):
    runs = [play(i, more) for i in range(300)]
    print("%-10s first victory %.1f h, altar and heroes %.1f h, ranks of the Deep after 20/40/60 h more: %s" % (
        name, mid([x[0] for x in runs]), mid([x[1] for x in runs]), "/".join(str(mid([x[2][h] for x in runs])) for h in (20, 40, 60))))
