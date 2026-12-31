"""Where the great blows of the guard bite, taken from the pictures themselves, so that what is drawn
is what hurts: python3 -I tools/final_masks.py <unpacked pack>. Writes data/final_masks.json: for each
strip the harmful frames as rows of a coarse grid, a row of ones and noughts, the leftmost cell first."""
import json, os, sys
import numpy as np
from PIL import Image

PACK = sys.argv[1]
CELL = 4  # World pixels to a cell; the strips are twice as dense.
index = {e["id"]: e for c in json.load(open(os.path.join(PACK, "index.json"))).values() if isinstance(c, list) for e in c}


def slashes(p):
    return (p[..., 3] > 200) & (p[..., 0] > 225) & (p[..., 2] > 195)


def gold(p):
    return (p[..., 3] > 200) & (p[..., 0] > 190) & (p[..., 1] > 130)


def solid(p):
    return p[..., 3] > 200


def bright(p):
    return (p[..., 3] > 200) & (p[..., :3].max(axis=-1) > 110)


STRIPS = {"fx-cuts-1": ([2, 3, 4], slashes, 0.4), "fx-cuts-2": ([2, 3, 4], slashes, 0.4), "fx-cuts-3": ([2, 3, 4], slashes, 0.4),
          "fx-halo-in": (range(1, 8), gold, 0.2), "fx-halo-out": (range(1, 8), gold, 0.2),
          "fx-orbs-start": (range(2, 12), solid, 0.45), "fx-orbs-loop": (range(16), solid, 0.45),
          "fx-crush": ([9, 10, 11], bright, 0.25), "fx-mirror": ([6, 7], bright, 0.3)}
out = {"cell": CELL, "strips": {}}
for sprite, (frames, test, share) in STRIPS.items():
    e = index[sprite]
    w, h = e["frame_w"], e["frame_h"]
    sheet = np.asarray(Image.open(os.path.join(PACK, e["file"])).convert("RGBA")).astype(int)
    step = CELL * 2
    cols, rows = -(-w // step), -(-h // step)
    found = {}
    for f in frames:
        harm = test(sheet[:, f * w:(f + 1) * w])
        lines = []
        for y in range(rows):
            bits = "".join("1" if harm[y * step:(y + 1) * step, x * step:(x + 1) * step].mean() >= share else "0" for x in range(cols))
            lines.append(bits)
        found[str(f)] = lines
    out["strips"][sprite] = found
    print(sprite, {f: round(sum(l.count("1") for l in ls) / cols / rows, 3) for f, ls in found.items()})
holes = np.asarray(Image.open(os.path.join(PACK, index["room-arena-gvard-4-holes"]["file"])).convert("RGBA")).astype(int)
out["holes"] = [[int(x), int(y)] for y, x in zip(*np.where((holes[..., 0] > 90) & (holes[..., 1] < 40)))]
print(len(out["holes"]), out["holes"][:60])
json.dump(out, open("data/final_masks.json", "w"), separators=(",", ":"))
