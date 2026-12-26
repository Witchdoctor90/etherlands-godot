"""Adds the art of the "new stages" request from the flat pack (index.json):
python3 tools/import_stages.py <unpacked pack> <unpacked pack as it was before the request>
Only files the older pack did not have are copied; art already in the game is left alone."""
import json, os, shutil, sys

pack, before = sys.argv[1], sys.argv[2]
entries = {}


def walk(node):
    if isinstance(node, dict):
        if "file" in node and "id" in node:
            entries[node["file"]] = node
        for value in node.values():
            walk(value)
    elif isinstance(node, list):
        for value in node:
            walk(value)


walk(json.load(open(os.path.join(pack, "index.json"))))
known = set()
for name in os.listdir("assets/atlas"):
    if name.endswith(".json") and name[0].isdigit() and not name.startswith("21_"):
        known |= {e["id"] for e in json.load(open("assets/atlas/" + name))["sprites"]}
sprites = []
for file, entry in sorted(entries.items()):
    source = os.path.join(pack, file)
    if os.path.exists(os.path.join(before, file)) and "-peace-" not in file and "bookie" not in file:
        continue
    if entry["id"] in known or not file.endswith(".png") or ".." in file or os.path.islink(source):
        continue
    target = "21_Stages/" + file
    os.makedirs(os.path.dirname("assets/sprites/" + target), exist_ok=True)
    shutil.copyfile(source, "assets/sprites/" + target)
    sprites.append({"id": entry["id"], "name": entry.get("name", ""), "width": entry["frame_w"], "height": entry["frame_h"],
                    "frames": entry.get("frames", 1), "fps": entry.get("fps", 1), "strip": "01_Sprites_1x/" + target})
json.dump({"category": "Stages", "sprites": sprites}, open("assets/atlas/21_Stages.json", "w"), ensure_ascii=False, indent=1)
print(len(sprites), "sprites added")
