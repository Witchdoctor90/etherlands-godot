#!/usr/bin/env python3
"""Draws the stalls of the merchant and the alchemist (assets/stall/*.png), two pixels of art to one of the world.
Three layers: the back wall behind the merchant, the counter with the awning before him, the rug on the floor."""
import random
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "stall"
W, H = 408, 208  # 204 x 104 in the world
BASE = 204       # where the counter meets the floor
rng = random.Random(7)


def c(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


LINE = c("150d1c")
WOOD = [c(x) for x in ("2c1a1e", "4a2b26", "6e4230", "95603c", "bf8850", "e0b070")]
RED = [c(x) for x in ("4e1026", "7d1a32", "ad2b3c", "d64a4c")]
CREAM = [c(x) for x in ("7a6470", "b09a94", "dccbb0", "f6ebcf")]
GOLD = [c(x) for x in ("6b3d17", "b0701f", "e8a92e", "ffe07a")]
GREEN = [c(x) for x in ("0c3a30", "14604a", "22906a", "4cc890")]
MOSS = [c(x) for x in ("0e2226", "143236", "1c4648", "2a605e")]
CLOTH = [c(x) for x in ("1a1230", "251a42", "342558", "46336f")]


class Sheet:
    def __init__(self, w=W, h=H):
        self.im = Image.new("RGBA", (w, h))
        self.p = self.im.load()
        self.w, self.h = w, h

    def dot(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = color

    def box(self, x0, y0, x1, y1, color):
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.dot(x, y, color)

    def outline(self):
        src = self.im.copy().load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + dx < self.w and 0 <= y + dy < self.h and src[x + dx, y + dy][3]:
                        self.p[x, y] = LINE
                        break


def plank(s, x0, y0, x1, y1, tone):
    """A board lying across: light on its upper edge, grain along it, dark below."""
    for y in range(y0, y1):
        for x in range(x0, x1):
            k = tone + (1 if y == y0 else -1 if y == y1 - 1 else 0)
            s.dot(x, y, WOOD[max(0, min(5, k))])
    for _ in range(max(1, (x1 - x0) * (y1 - y0) // 90)):
        x, y, n = rng.randrange(x0, x1), rng.randrange(y0 + 1, max(y0 + 2, y1 - 1)), rng.randrange(4, 14)
        for i in range(n):
            if x + i < x1 - 1:
                s.dot(x + i, y, WOOD[max(0, tone - 1)])


def post(s, x, y0, y1):
    tones = [2, 4, 3, 3, 2, 1, 0]
    for y in range(y0, y1):
        for i, k in enumerate(tones):
            s.dot(x + i, y, WOOD[k])
    for y in (y0 + 6, y1 - 12):
        for yy in range(y, y + 4):
            for i in range(-1, 8):
                s.dot(x + i, yy, GOLD[2 if yy == y else 1 if i < 5 else 0])


def bottle(s, x, y, tones):
    """Stands with its foot on y."""
    h = rng.choice((9, 11, 13))
    w = rng.choice((6, 7, 8))
    for yy in range(h):
        for xx in range(w):
            corner = yy in (0, h - 1) and xx in (0, w - 1)
            if not corner:
                s.dot(x + xx, y - h + yy, tones[2] if xx < 2 else tones[0] if xx >= w - 2 else tones[1])
    s.dot(x + 1, y - h + 2, c("ffffff"))
    s.dot(x + 1, y - h + 3, tones[3])
    m = x + w // 2 - 1
    s.box(m, y - h - 3, m + 3, y - h, tones[2])
    s.box(m, y - h - 5, m + 3, y - h - 3, WOOD[4])
    return w


def flask(s, x, y, tones):
    """A round flask on a shelf, half full."""
    r = rng.choice((5, 6, 7))
    for yy in range(-r, r + 1):
        for xx in range(-r, r + 1):
            d = (xx * xx + yy * yy) ** 0.5
            if d <= r:
                full = yy > -r * 0.3
                k = tones[3] if yy == int(-r * 0.3) + 1 else tones[2] if xx < -1 else tones[1] if xx < r * 0.5 else tones[0]
                s.dot(x + r + xx, y - r - 1 + yy, k if full or d > r - 1.2 else c("5a7c84"))
    s.dot(x + r - 2, y - r - 3, c("ffffff"))
    s.box(x + r - 1, y - 2 * r - 6, x + r + 2, y - 2 * r - 1, c("9cc4c8"))
    s.box(x + r - 2, y - 2 * r - 8, x + r + 3, y - 2 * r - 6, WOOD[4])
    return 2 * r + 1


def herbs(s, x, y):
    """A bunch hung to dry."""
    s.box(x + 5, y, x + 6, y + 6, CREAM[2])
    for i in range(26):
        a, b = rng.randrange(0, 11), rng.randrange(6, 22)
        if abs(a - 5) > (b - 3) * 0.45:
            continue
        s.box(x + a, y + b, x + a + 2, y + b + 3, rng.choice((GREEN[1], GREEN[2], GREEN[3], c("7aa83c"))))
    s.box(x + 3, y + 5, x + 8, y + 8, RED[2])


def back(name, cloth, alchemy):
    s = Sheet()
    # A curtain in folds.
    for y in range(66, 172):
        for x in range(12, W - 12):
            fold = (x + (y // 40)) % 22
            k = 3 if fold < 3 else 2 if fold < 9 else 1 if fold < 17 else 0
            if y < 84:
                k = max(0, k - 1)
            s.dot(x, y, cloth[k])
    glass = [[c(a) for a in t] for t in (("7a1838", "c2304c", "ee6a6c", "ffc0b0"), ("16407a", "2c78c8", "66b8f0", "c8f0ff"),
             ("1c5a34", "34a050", "7cdc70", "d8ffb0"), ("54207c", "8c3cc0", "c078ec", "f0c8ff"), ("7a4c10", "d08c20", "f8c850", "fff0a8"))]
    # Two shelves on each side; the merchant stands between them.
    for x0, x1 in ((24, 142), (W - 142, W - 24)):
        for y in (112,):
            plank(s, x0, y, x1, y + 5, 3)
            s.box(x0 + 2, y + 5, x1 - 2, y + 7, cloth[0])
            x = x0 + 5
            while x < x1 - 12:
                if alchemy:
                    x += flask(s, x, y, rng.choice(glass)) + rng.choice((4, 6))
                elif rng.random() < 0.2:
                    # A pile of books.
                    n = rng.choice((2, 3))
                    for i in range(n):
                        t = rng.choice(glass)
                        s.box(x, y - 4 * (i + 1), x + 13 - i, y - 4 * i, t[0])
                        s.box(x, y - 4 * (i + 1), x + 13 - i, y - 4 * i - 2, t[1])
                        s.box(x + 11 - i, y - 4 * (i + 1) + 1, x + 13 - i, y - 4 * i - 1, CREAM[2])
                    x += 17
                else:
                    x += bottle(s, x, y, rng.choice(glass)) + rng.choice((4, 6, 9))
    if alchemy:
        for x in (150, 246, 36, 96, 300, 360):
            herbs(s, x, 70 if 140 < x < 260 else 118)
    s.outline()
    s.im.save(OUT / (name + "back.png"))


def front(name, main, word, alchemy):
    s = Sheet()
    post(s, 8, 60, BASE - 2)
    post(s, W - 15, 60, BASE - 2)
    # The counter: its top seen from above, then the boards of its face.
    for i, y in enumerate((148, 154, 160)):
        plank(s, 4, y, W - 4, y + 6, 4)
    s.box(4, 147, W - 4, 148, WOOD[5])
    s.box(4, 166, W - 4, 169, WOOD[5])
    s.box(4, 169, W - 4, 172, WOOD[1])
    x = 8
    while x < W - 8:
        n = min(24, W - 8 - x)
        for y in range(172, BASE):
            for xx in range(x, x + n):
                edge = xx == x or xx == x + n - 1
                k = 1 if edge or y < 176 else 3 if xx < x + 3 else 2
                s.dot(xx, y, WOOD[k])
        for _ in range(3):
            gx, gy, gn = rng.randrange(x + 4, x + n - 2) if n > 8 else x + 2, rng.randrange(178, BASE - 10), rng.randrange(5, 12)
            for i in range(gn):
                s.dot(gx, min(BASE - 1, gy + i), WOOD[1])
        for y in (178, BASE - 7):
            s.box(x + n // 2 - 1, y, x + n // 2 + 1, y + 2, GOLD[1])
        x += n
    s.box(4, BASE - 3, W - 4, BASE, WOOD[0])
    # A red runner with a gold hem under the wares.
    for y in range(150, 178):
        for x in range(26, W - 26):
            hang = y >= 168
            k = 2 if not hang else 1
            if y < 152:
                k = 3
            if hang and (x // 7) % 3 == 0:
                k = 0
            s.dot(x, y, main[k])
    s.box(26, 174, W - 26, 176, GOLD[2])
    s.box(26, 176, W - 26, 178, GOLD[1])
    # The awning: stripes that widen towards the viewer, a scalloped hem.
    top, hem, end = 26, 60, 72
    mid = W / 2
    for y in range(top, end + 1):
        t = min(1.0, (y - top) / (hem - top))
        half = (mid - 24) + 22 * t
        for x in range(int(mid - half), int(mid + half) + 1):
            u = (x - mid) / half * 8.5
            band = int(u + 100.5)
            into = (u + 100.5) % 1.0
            if y >= hem:
                # Each stripe ends in a half-round.
                d = abs(into - 0.5) * 2
                if y - hem > 12 * (1 - d * d) ** 0.5:
                    continue
            tones = main if band % 2 else CREAM
            k = 3 if y < top + 6 else 2
            if into > 0.8:
                k -= 1
            if y >= hem:
                k -= 1
            if y in (hem, hem + 1):
                k = 0
            s.dot(x, y, tones[max(0, k)])
    s.box(24, top - 3, W - 24, top, WOOD[4])
    s.box(24, top, W - 24, top + 1, WOOD[1])
    # The sign: a coin and the word on a board hung over the awning.
    long = (len(word) * 19 + 46) // 2
    x0, x1, y0, y1 = int(mid) - long, int(mid) + long, 2, 40
    for yy in range(3):
        plank(s, x0, y0 + 2 + yy * 12, x1, y0 + 2 + (yy + 1) * 12, 2)
    s.box(x0, y0, x1, y0 + 2, GOLD[3])
    s.box(x0, y1 - 2, x1, y1, GOLD[1])
    s.box(x0, y0, x0 + 2, y1, GOLD[2])
    s.box(x1 - 2, y0, x1, y1, GOLD[1])
    cx, cy = x0 + 20, 21
    if alchemy:
        s.box(cx - 3, cy - 13, cx + 4, cy - 10, CREAM[3])
        s.box(cx - 2, cy - 10, cx + 3, cy - 4, c("9cc4c8"))
    for y in range(-11, 12):
        for x in range(-11, 12):
            d = (x * x + y * y) ** 0.5
            if alchemy:
                yy = y - 3
                d = (x * x + yy * yy) ** 0.5
                if d <= 8:
                    s.dot(cx + x, cy + y, c("9cc4c8") if d > 6.8 or yy < -2 else GREEN[3] if x + yy < -3 else GREEN[2])
            elif d <= 11:
                k = 1 if d > 9 else 3 if x + y < -7 else 2
                s.dot(cx + x, cy + y, GOLD[k])
    for y in range(-6, 7) if not alchemy else ():
        s.box(cx - 1, cy + y, cx + 2, cy + y + 1, GOLD[0])
    glyphs = {"S": ("01111", "11000", "11000", "01110", "00011", "00011", "11110"),
              "H": ("11011", "11011", "11011", "11111", "11011", "11011", "11011"),
              "O": ("01110", "11011", "11011", "11011", "11011", "11011", "01110"),
              "T": ("11111", "01110", "01110", "01110", "01110", "01110", "01110"),
              "I": ("01110", "01110", "01110", "01110", "01110", "01110", "01110"),
              "N": ("11011", "11111", "11111", "11111", "11011", "11011", "11011"),
              "P": ("11110", "11011", "11011", "11110", "11000", "11000", "11000")}
    gx = x0 + 40
    for letter in word:
        for shade in (LINE, GOLD[3]):
            o = 2 if shade == LINE else 0
            for r, row in enumerate(glyphs[letter]):
                for q, bit in enumerate(row):
                    if bit == "1":
                        s.box(gx + q * 3 + o, 10 + r * 3 + o, gx + q * 3 + 3 + o, 10 + r * 3 + 3 + o, shade)
        gx += 19
    # A lantern on each post.
    for lx in (11, W - 12):
        s.box(lx - 1, 74, lx + 1, 82, WOOD[0])
        s.box(lx - 6, 82, lx + 6, 85, GOLD[1])
        s.box(lx - 5, 85, lx + 5, 96, c("ffb63a"))
        s.box(lx - 3, 87, lx + 3, 95, c("fff2b0"))
        s.box(lx - 6, 96, lx + 6, 99, GOLD[1])
        s.box(lx - 1, 85, lx + 1, 96, GOLD[0])
    s.outline()
    s.im.save(OUT / (name + "front.png"))


def rug(name, main):
    s = Sheet(368, 60)
    for y in range(60):
        for x in range(368):
            edge = min(x, 367 - x, y, 59 - y)
            if x < 4 or x > 363:
                if y % 4 < 2:
                    s.dot(x, y, CREAM[1])
                continue
            edge = min(x - 4, 363 - x, y, 59 - y)
            if edge < 2:
                k = main[0]
            elif edge < 5:
                k = GOLD[1]
            elif edge < 7:
                k = main[0]
            else:
                a, b = (x - 184) % 48, (y - 30)
                d = abs(a - 24) + abs(b) * 1.1
                k = GOLD[1] if 15 < d < 18 else main[2] if d < 6 else main[0] if (x + y) % 9 == 0 else main[1]
            s.dot(x, y, k)
    s.im.save(OUT / (name + "rug.png"))


OUT.mkdir(parents=True, exist_ok=True)
for who, tones, wall, sign in (("merchant-", RED, CLOTH, "SHOP"), ("alchemist-", GREEN, MOSS, "POTIONS")):
    rng.seed(7)
    back(who, wall, who == "alchemist-")
    front(who, tones, sign, who == "alchemist-")
    rug(who, tones)
