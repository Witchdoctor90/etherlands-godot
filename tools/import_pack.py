"""Copies the art of a new version of the pack into the game: python3 tools/import_pack.py <unpacked Neon-Dungeon-Pixel-Pack>"""
import glob, json, os, shutil, sys
pack = sys.argv[1]
shutil.copytree(pack + "/01_Sprites_1x", "assets/sprites", dirs_exist_ok=True)
for atlas in glob.glob(pack + "/04_Atlas/*.json"):
    shutil.copy(atlas, "assets/atlas/")
# The game draws the weapon itself, so the heroes wear the strips with empty hands.
entries = {e["id"]: e for e in json.load(open(pack + "/04_Atlas/02_Heroes.json"))["sprites"]}
for id, entry in entries.items():
    if id + "-bare" in entries:
        target = entry["strip"].replace("01_Sprites_1x/", "assets/sprites/")
        shutil.copy(pack + "/" + entries[id + "-bare"]["strip"], target)
