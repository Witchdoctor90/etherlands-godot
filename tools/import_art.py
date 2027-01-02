"""Brings the art of a flat pack (index.json) into the game:
python3 -I tools/import_art.py <unpacked pack>

Dense art keeps its pixels but not its size: every entry says how many of its pixels make one
pixel of the world ("density"), and width and height stay in world pixels. Heavy strips lose
their empty borders and are folded into grids, so that no sheet is wider than a phone takes."""
import glob, json, os, re, shutil, sys
import numpy as np
from PIL import Image

PACK = sys.argv[1]
ROOT = "assets/sprites/"
# Room left round a trimmed frame: the contour of rim.gdshader is drawn there.
MARGIN = 12
LIMIT = 4096
NEW_ATLAS = "22_Art"
# Wings, tails and long backs: at the common scale these would outweigh stronger foes.
BROAD = ["lib-book", "spider", "hoard-drake", "bat", "cave-bat", "garden-bee", "lib-ink", "wolf", "ice-wolf", "skullfly",
         "hoard-dragon", "cave-bear", "cave-batking", "mini-cave", "mini-garden"]

# Waits for the fight it belongs to, so that nobody downloads it before it is played.
LATER = r"boss-lastknight|por-boss-lastknight|fx-(kboss|past|floorsword|chain)|scene-(arena-knight|end-helm|end-return|final-hall|final-dim)$" \
    r"|ui-glitchfont-sample$|fx-final-fakewin-peek-p2$|bg-ui-debris-far$"
# The guard's fight is drawn twice as dense throughout, whatever the shelf it lies on.
GUARD = r"fx-(cuts|halo|feather|feathers|pillar|blink|dim|hands|ribs|orb|orbs|crush|mirror|final|echo|stop|run|fall|mode|plat|ui-hand|part|rift)-?" \
    r"|fx-rewind-|ui-(mode|tell)-|ui-(hp|mp|attack|aim|skill)-(states|cracks|break|broken|restore|shard)|ui-reward-(common|rare|epic)|ui-glitchfont" \
    r"|room-(dim|hp-platform|mp-platform|glitch|ui)-|plat-|fall-|bg-(ui|fall|dim|rift)"

# Whole-screen pictures that lie over others; the pack has saved some of them without their transparency.
SEE_THROUGH = r"fx-|ui-|fall-eye|bg-(ui-(guard|cracks|debris)|rift-(mid|near|front|glitch))|scene-dim-[a-z]+-hero-"

index = json.load(open(os.path.join(PACK, "index.json"), encoding="utf-8"))
pack = {}
for category, entries in index.items():
    if isinstance(entries, list):
        for entry in entries:
            pack[entry["id"]] = (category, entry)

# Seen from the side a hero keeps the weapon in hand; the hall below has only the strips with empty hands.
for hero in ("knight", "mage", "archer", "rogue", "priest", "engineer"):
    for animation in ("idle", "run", "hit"):
        category, entry = pack["hero-%s-%s" % (hero, animation)]
        pack["hero-%s-side-%s" % (hero, animation)] = (category, entry)

atlases = {}
where = {}
for path in sorted(glob.glob("assets/atlas/[0-9]*.json")):
    name = os.path.basename(path)[:-5]
    atlases[name] = json.load(open(path, encoding="utf-8"))
    for entry in atlases[name]["sprites"]:
        where[entry["id"]] = (name, entry)
atlases.setdefault(NEW_ATLAS, {"category": "Art", "sprites": []})


def wanted(sprite):
    """Old versions, the cheap skins nobody wears yet and the armed heroes stay in the pack."""
    if re.match(LATER, sprite):
        return False
    if re.search(r"-v1$|-skin[123](-bare)?$|-bare$", sprite):
        return False
    return not re.match(r"por-hero-.*-skin[123]$", sprite)


def density(sprite, category, entry):
    width, height = entry["frame_w"], entry["frame_h"]
    # Size means weight in this game: foes are drawn denser, so that the common ones stay below the hero.
    if category in ("enemies", "mini") and width >= 96:
        broad = re.match(r"(%s)(-(idle|move|windup|attack|shoot|hit|death))?$" % "|".join(BROAD), sprite)
        return (3.5 if broad else 2.6) if category == "mini" else (4.5 if broad else 3.5)
    old = where.get(sprite, (None, None))[1]
    if re.match(GUARD, sprite) and category in ("fx", "ui", "rooms", "bg") and not re.match(r"fx-falling|fx-rift$", sprite):
        return 2
    if old:
        if "density" in old:
            return old["density"]
        return 2 if width >= old["width"] * 1.9 and category not in ("ui", "tiles") else 1
    # Areas of skin abilities are drawn pixel for pixel with the world.
    if re.match(r"fx-.*-skin-", sprite):
        return 2 if re.search(r"-(trail|flash|revive)$", sprite) else 1
    if sprite.startswith("charm-"):
        return 2
    if category in ("heroes", "weapons"):
        return 2 if sprite.startswith(("hero-", "gun-", "st-", "nm-")) or width >= 64 else 1
    if category == "por":
        return 2 if width >= 96 else 1
    if category == "scenes":
        return 2 if width >= 960 else 1
    if category == "npcs":
        return 2 if width >= 48 else 1
    if category == "bosses":
        return 2 if width >= 192 or sprite.endswith("proj") else 1
    return 1


def bare(sprite):
    """The strip the game shows under this id: heroes wear the one with empty hands."""
    match = re.match(r"(hero-(?:knight|mage|archer|rogue|priest|engineer)-[a-z]+)$", sprite)
    # Seen from the side the hero is drawn whole, with the weapon in the hand.
    if match and not re.search(r"-(jump|air|land|ledge|fall)$", sprite) and sprite + "-bare" in pack:
        return pack[sprite + "-bare"][1]
    return pack[sprite][1]


def uncover(image):
    """Pure black, which no drawing of the pack uses, back to nothing."""
    pixels = np.array(image)
    pixels[(pixels[..., :3] == 0).all(axis=-1)] = 0
    return Image.fromarray(pixels, "RGBA")


def union_box(image, width, frames):
    box = None
    for i in range(frames):
        found = image.crop((i * width, 0, (i + 1) * width, image.height)).getchannel("A").getbbox()
        if found:
            box = found if box is None else (min(box[0], found[0]), min(box[1], found[1]),
                                             max(box[2], found[2]), max(box[3], found[3]))
    return box or (0, 0, 1, 1)


count = 0
for sprite, (category, _) in sorted(pack.items()):
    if not wanted(sprite):
        continue
    source_entry = bare(sprite)
    source = os.path.join(PACK, source_entry["file"])
    if os.path.islink(source) or ".." in source_entry["file"] or not source.endswith(".png"):
        continue
    width, height, frames = source_entry["frame_w"], source_entry["frame_h"], source_entry.get("frames", 1)
    thick = density(sprite, category, source_entry)
    atlas, entry = where.get(sprite, (None, None))
    if entry is None:
        atlas = NEW_ATLAS
        folder = os.path.dirname(source_entry["file"])
        entry = {"id": sprite, "name": source_entry.get("name", ""), "strip": "01_Sprites_1x/22_Art/%s/%s.png" % (folder, sprite)}
        atlases[atlas]["sprites"].append(entry)
    target = ROOT + entry["strip"].replace("01_Sprites_1x/", "")
    os.makedirs(os.path.dirname(target), exist_ok=True)
    for key in ("density", "pw", "ph", "cols", "trim"):
        entry.pop(key, None)
    for key in ("grip", "muzzle", "hands", "stride"):
        if key in source_entry:
            entry[key] = source_entry[key]
    entry.update(width=width / thick, height=height / thick, frames=frames, fps=source_entry.get("fps", 0))
    if thick == 1 and width * frames <= 2048:
        shutil.copyfile(source, target)
    else:
        image = Image.open(source)
        lost = image.mode == "P" and "transparency" not in image.info and re.match(SEE_THROUGH, sprite)
        image = image.convert("RGBA")
        if lost:
            image = uncover(image)
        assert image.size == (width * frames, height), (sprite, image.size)
        box = union_box(image, width, frames)
        # Whole screens are kept whole: there is nothing to cut and nothing to outline.
        room = 0 if category in ("scenes", "screen", "bg") else MARGIN
        x, y = box[0] - room, box[1] - room
        w, h = box[2] + room - x, box[3] + room - y
        cols = max(1, min(frames, LIMIT // w))
        rows = (frames + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * w, rows * h))
        for i in range(frames):
            frame = image.crop((i * width, 0, (i + 1) * width, height))
            sheet.paste(frame.crop((x, y, x + w, y + h)), (i % cols * w, i // cols * h))
        assert sheet.height <= LIMIT, (sprite, sheet.size)
        sheet.save(target)
        entry.update(density=thick, pw=width, ph=height, cols=cols, trim=[x, y, w, h])
    count += 1

# The cheap skins of the older pack were never worn: their strips go.
dropped = 0
for name, atlas in atlases.items():
    kept = []
    for entry in atlas["sprites"]:
        if re.search(r"-skin[123](-bare)?$|-bare$", entry["id"]) and entry["id"].startswith(("hero-", "por-hero-")):
            path = ROOT + entry["strip"].replace("01_Sprites_1x/", "")
            for file in (path, path + ".import"):
                if os.path.exists(file):
                    os.remove(file)
            dropped += 1
        else:
            kept.append(entry)
    atlas["sprites"] = kept
    with open("assets/atlas/%s.json" % name, "w", encoding="utf-8") as out:
        json.dump(atlas, out, ensure_ascii=False, indent=1)
print(count, "sprites written,", dropped, "old entries dropped")
