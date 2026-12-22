"""Rebuilds the hero strips of the pack without the weapon drawn into them.

The game draws the equipped weapon as its own sprite, so a hero must be bare handed.
usage: python3 -I tools/strip_hero_weapons.py <folder of the untouched pack>
Death strips stay as the pack has them: the weapon falls with the hero.
"""
import sys
from pathlib import Path
from PIL import Image

PACK = Path(sys.argv[1]) / "01_Sprites_1x" / "02_Heroes"
OUT = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "02_Heroes"
INK = (11, 8, 22, 255)
SHADOW = (23, 18, 41, 255)
CLEAR = (0, 0, 0, 0)

# Per hero: row -> (first column, last column) of the body; other pixels of the row go.
KEEP = {
    "knight": {12: (0, 16), 13: (0, 15), 14: (0, 15), 15: (0, 15), 16: (0, 16), 17: (0, 16), 18: (0, 16), 19: (0, 16),
               20: (0, 16), 21: (0, 18), 22: (0, 19), 23: (0, 18)},
    "mage": {0: (0, 15), 1: (0, 15), 2: (0, 15), 3: (0, 16), **{y: (0, 15) for y in range(4, 9)},
             **{y: (0, 16) for y in range(9, 19)}},
    "archer": {**{y: (0, 15) for y in range(5, 15)}, 7: (0, 14), **{y: (0, 16) for y in range(15, 19)}},
    "rogue": {13: (7, 17), 14: (7, 15), 15: (8, 16), **{y: (8, 17) for y in range(16, 20)}},
    "priest": {13: (0, 18), 14: (0, 16), 15: (0, 16), 16: (0, 16), 17: (0, 17), 18: (0, 17), 19: (0, 18),
               20: (0, 19), 21: (0, 19), 22: (0, 19), 23: (0, 19)},
    "engineer": {**{y: (0, 15) for y in range(7, 15)}},
}
# Particles of the pack's own cast that belong to the hero, not to the weapon.
ACCENT = {
    "knight": ["#ffe45e", "#ffa62e", "#ffffff"], "mage": ["#27d3f5", "#aef4ff", "#ffffff"],
    "archer": ["#5cf07f", "#ffffff"], "rogue": ["#ff5d6c", "#ffffff"],
    "priest": ["#ffe45e", "#ffa62e", "#ffffff"], "engineer": ["#ffe45e", "#27d3f5", "#ffffff"],
}


def frames(hero, animation):
    strip = Image.open(PACK / hero / f"hero-{hero}-{animation}.png").convert("RGBA")
    side = strip.height
    return [strip.crop((i * side, 0, (i + 1) * side, side)) for i in range(strip.width // side)]


def save(hero, animation, pictures):
    strip = Image.new("RGBA", (24 * len(pictures), 24), CLEAR)
    for i, picture in enumerate(pictures):
        strip.paste(picture, (i * 24, 0))
    strip.save(OUT / hero / f"hero-{hero}-{animation}.png")


def shift(picture, dx, dy):
    moved = Image.new("RGBA", (24, 24), CLEAR)
    moved.paste(picture, (dx, dy))
    return moved


def outline(picture):
    """Closes the dark edge where a weapon was cut away."""
    before = picture.copy().load()
    pixels = picture.load()
    for y in range(20):
        for x in range(24):
            if before[x, y][3]:
                continue
            for i, j in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= i < 24 and 0 <= j < 24 and before[i, j][3] == 255 and before[i, j] not in (INK, SHADOW):
                    pixels[x, y] = INK
                    break


def cut(hero, picture, dx=0, dy=0):
    pixels = picture.load()
    for row, (first, last) in KEEP[hero].items():
        # The body bobs while running; the shadow rows stay where they are.
        y = row + dy if row < 20 else row
        if not 0 <= y < 24:
            continue
        for x in range(24):
            if not first <= x - dx <= last:
                # The shadow stays under the feet.
                pixels[x, y] = SHADOW if pixels[x, y] == SHADOW else CLEAR


def engineer_torso(picture, dx=0):
    """The gun covers the engineer's chest: paint the overalls back."""
    orange, brown, deep, yellow = (255, 166, 46, 255), (122, 76, 48, 255), (213, 106, 20, 255), (255, 228, 94, 255)
    rows = {11: [deep, orange, orange, orange, orange, deep], 12: [brown, brown, yellow, yellow, brown, brown],
            13: [orange, orange, orange, orange, orange, deep]}
    pixels = picture.load()
    for y, colors in rows.items():
        for x, color in enumerate(colors):
            pixels[9 + x + dx, y] = color
        pixels[15 + dx, y] = INK
    pixels[14 + dx, 12] = (176, 136, 80, 255)


def bare(hero, source, dx=0, dy=0):
    picture = source.copy()
    cut(hero, picture, dx, dy)
    if hero == "engineer":
        engineer_torso(picture, dx)
    outline(picture)
    return picture


def offset(a, b):
    """How far the head of frame b sits from the head of frame a."""
    def cost(move):
        first, second = a.load(), b.load()
        dx, dy = move
        return sum(first[x, y] != second[x + dx, y + dy] for y in range(2, 9) for x in range(5, 16))
    return min(((dx, dy) for dx in (0, 1, -1, 2) for dy in (0, -1, 1)), key=cost)


def rotate(picture, angle):
    body = picture.copy()
    pixels = body.load()
    for y in range(20, 24):
        for x in range(24):
            if y >= 21 or pixels[x, y] == SHADOW:
                pixels[x, y] = CLEAR
    return body.rotate(angle, Image.NEAREST, center=(11.5, 13))


for hero in KEEP:
    original = frames(hero, "idle")
    idle = [bare(hero, f) for f in original]
    save(hero, "idle", idle)

    run = []
    for f in frames(hero, "run"):
        dx, dy = offset(original[0], f)
        run.append(bare(hero, f, dx, dy))
    save(hero, "run", run)

    base = idle[0]
    save(hero, "shoot", [shift(base, dx, 0) for dx in (0, -1, -1, 0)])
    save(hero, "attack", [shift(base, dx, 0) for dx in (-1, 1, 2, 0)])

    white = base.copy()
    pixels = white.load()
    for y in range(24):
        for x in range(24):
            if pixels[x, y][3] and pixels[x, y] not in (INK, SHADOW):
                pixels[x, y] = (255, 255, 255, 255)
    save(hero, "hit", [white, base])

    accent = {tuple(bytes.fromhex(c[1:])) + (255,) for c in ACCENT[hero]}
    for animation in ("ability", "revive"):
        result = []
        for f in frames(hero, animation):
            picture = base.copy()
            new, old, out = f.load(), original[0].load(), picture.load()
            for y in range(24):
                for x in range(24):
                    # Only the ring and sparks around the body, not the moved weapon.
                    far = (x - 11.5) ** 2 / 64 + (y - 13) ** 2 / 90 >= 0.55
                    if y < 20 and far and new[x, y] != old[x, y] and new[x, y] in accent:
                        out[x, y] = new[x, y]
            result.append(picture)
        save(hero, animation, result)

    save(hero, "dodge", [rotate(base, a) for a in (-25, -90, -180, -270, -335)])
    print(hero, "done")
