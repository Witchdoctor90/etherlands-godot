#!/usr/bin/env python3
"""The fallen knight of the story without the piece of the gate on his back: python3 tools/story_knight.py

In the pack he drags the gate along. The story shows him the moment he takes the shard, where nobody
could say what those bars are. Repaints the two strips the story uses into assets/sprites/23_Story.
"""
import json, os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, label

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES = os.path.join(ROOT, "assets/sprites")
CANVAS = (352, 288)
# Where bars show on the first frame of his calm, and what more of them the fury shows.
BARS = [[(136, 30), (245, 30), (245, 109), (136, 109)], [(136, 109), (150, 109), (150, 130), (146, 132), (136, 132)],
        [(173, 109), (245, 109), (245, 148), (182, 148), (182, 121)], [(201, 148), (245, 148), (245, 176), (203, 176)],
        [(221, 176), (245, 176), (245, 206), (226, 206)], [(146, 180), (157, 188), (157, 202), (150, 206), (146, 206)]]
FURY = [[(126, 80), (145, 80), (145, 134), (136, 146), (126, 146)], [(196, 146), (255, 146), (255, 232), (192, 232)]]
OUTLINE = (16, 12, 28, 255)


def channels(a): return [a[..., i].astype(int) for i in range(3)]


def plume(a):
    """The middle of his red crest: the bars move with it."""
    r, g, b = channels(a)
    red = (r > 215) & (g < 125) & (b < 125) & (a[..., 3] > 0)
    red[:, :140] = False
    y, x = np.nonzero(red)
    return x.mean(), y.mean()


def clean(a, still, areas):
    x, y = plume(a)
    dx, dy = round(x - still[0]), round(y - still[1])
    mask = Image.new("1", CANVAS)
    for area in areas:
        ImageDraw.Draw(mask).polygon([(px + dx, py + dy) for px, py in area], fill=1)
    mask = np.array(mask)
    r, g, b = channels(a)
    pink = ((r - g > 45) & (b - g > 10)) | (r - g > 70)
    gold = (r >= g) & (g >= b - 4) & (r - b > 25) & (r - g < 75)
    keep = (pink | (np.maximum(np.maximum(r, g), b) >= 185) & ~gold) & (a[..., 3] > 0)
    # A glint on a bar is as bright as a crystal, but it stands alone.
    spots, count = label(keep & mask, np.ones((3, 3)))
    for i in range(1, count + 1):
        spot = spots == i
        if (pink & spot).sum() < 2 and spot.sum() < 60 and not (binary_dilation(spot) & keep & ~mask).any():
            keep[spot] = False
    gone = mask & ~keep & (a[..., 3] > 0)
    out = a.copy()
    out[gone] = 0
    out[gone & binary_dilation(keep & mask, [[0, 1, 0], [1, 1, 1], [0, 1, 0]])] = OUTLINE
    return out


def main():
    bosses = {s["id"]: s for s in json.load(open(os.path.join(ROOT, "assets/atlas/06_Bosses.json")))["sprites"]}
    os.makedirs(os.path.join(SPRITES, "23_Story"), exist_ok=True)
    entries, still = [], None
    for source, name in (("boss-knight-ridle", "story-knight-lost"), ("boss-knight-enrage", "story-knight-takes")):
        entry = bosses[source]
        sheet = np.array(Image.open(os.path.join(SPRITES, entry["strip"].replace("01_Sprites_1x/", ""))).convert("RGBA"))
        left, top, wide, high = entry["trim"]
        result = sheet.copy()
        for i in range(entry["frames"]):
            x, y = i % entry["cols"] * wide, i // entry["cols"] * high
            canvas = np.zeros((CANVAS[1] + 40, CANVAS[0] + 40, 4), np.uint8)
            canvas[top:top + high, left:left + wide] = sheet[y:y + high, x:x + wide]
            frame = canvas[:CANVAS[1], :CANVAS[0]]
            still = still or plume(frame)
            # He carries nothing yet until the white flash is over.
            if source.endswith("ridle") or i > 7:
                frame = clean(frame, still, BARS + (FURY if source.endswith("enrage") and i < 13 else []))
            canvas[:CANVAS[1], :CANVAS[0]] = frame
            result[y:y + high, x:x + wide] = canvas[top:top + high, left:left + wide]
        Image.fromarray(result).save(os.path.join(SPRITES, "23_Story", name + ".png"))
        kept = {k: entry[k] for k in ("width", "height", "frames", "fps", "density", "pw", "ph", "cols", "trim")}
        entries.append({"id": name, "name": name, **kept, "strip": "01_Sprites_1x/23_Story/%s.png" % name})
    with open(os.path.join(ROOT, "assets/atlas/23_Story.json"), "w") as out:
        json.dump({"category": "Story", "folder": "23_Story", "pixel_art": True, "sprites": entries}, out, indent=1)


main()
