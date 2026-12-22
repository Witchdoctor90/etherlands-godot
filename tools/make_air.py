"""Stand-in air art, drawn from the pack's ice strips. Replace the PNGs with real ones when they exist."""
import json, os
from PIL import Image
SRC = "assets/sprites/09_Effects"
OUT = "assets/sprites/09_Effects/air"
os.makedirs(OUT, exist_ok=True)
# Darkest to lightest: a deep blue, far from the pale cyan of ice.
RAMP = [(34, 66, 62), (62, 118, 106), (104, 172, 152), (150, 214, 192), (200, 240, 224), (242, 255, 250)]
def recolour(path):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                v = (0.3 * r + 0.59 * g + 0.11 * b) / 255
                px[x, y] = RAMP[min(len(RAMP) - 1, int(v * v * len(RAMP)))] + (a,)
    return im
entries = []
def add(name, title, size, frames, fps):
    path = "01_Sprites_1x/09_Effects/air/%s.png" % name
    entries.append({"id": name, "name": title, "width": size, "height": size, "frames": frames, "fps": fps, "strip": path, "group": "air"})
for kind, folder, size, frames, fps in [("proj", "proj", 8, 4, 12), ("hit", "impact", 16, 6, 12), ("nova", "nova", 24, 6, 12), ("glyph", "glyph", 24, 6, 10)]:
    recolour("%s/%s/fx-ice-%s.png" % (SRC, folder, kind)).save("%s/fx-air-%s.png" % (OUT, kind))
    add("fx-air-%s" % kind, "Air: %s" % kind, size, frames, fps)
json.dump({"category": "Air", "folder": "09_Effects/air", "pixel_art": True, "sprites": entries},
          open("assets/atlas/99_Air.json", "w"), indent=1)
