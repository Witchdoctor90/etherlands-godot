"""Stand-in water art, drawn from the pack's ice strips. Replace the PNGs with real ones when they exist."""
import json, os
from PIL import Image, ImageDraw
SRC = "assets/sprites/09_Effects"
OUT = "assets/sprites/09_Effects/water"
os.makedirs(OUT, exist_ok=True)
# Darkest to lightest: a deep blue, far from the pale cyan of ice.
RAMP = [(10, 16, 56), (20, 42, 120), (28, 76, 190), (44, 118, 236), (112, 174, 255), (206, 232, 255)]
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
    path = "01_Sprites_1x/09_Effects/water/%s.png" % name
    entries.append({"id": name, "name": title, "width": size, "height": size, "frames": frames, "fps": fps, "strip": path, "group": "water"})
for kind, folder, size, frames, fps in [("proj", "proj", 8, 4, 12), ("hit", "impact", 16, 6, 12), ("nova", "nova", 24, 6, 12), ("glyph", "glyph", 24, 6, 10)]:
    recolour("%s/%s/fx-ice-%s.png" % (SRC, folder, kind)).save("%s/fx-water-%s.png" % (OUT, kind))
    add("fx-water-%s" % kind, "Water: %s" % kind, size, frames, fps)
# The wet mark: two drops falling past the head.
wet = Image.new("RGBA", (96, 16))
d = ImageDraw.Draw(wet)
for f in range(6):
    for x, start in ((4, 0), (11, 3)):
        y = 2 + ((f + start) % 6) * 2
        d.point((f * 16 + x, y), RAMP[4] + (255,))
        d.rectangle([f * 16 + x - 1, y + 1, f * 16 + x + 1, y + 2], RAMP[3] + (255,))
        d.point((f * 16 + x, y + 3), RAMP[2] + (255,))
wet.save(OUT + "/fx-st-wet.png")
add("fx-st-wet", "Status: wet", 16, 6, 10)
json.dump({"category": "Water", "folder": "09_Effects/water", "pixel_art": True, "sprites": entries},
          open("assets/atlas/99_Water.json", "w"), indent=1)
