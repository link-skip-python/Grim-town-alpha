"""Writes maps/needs.json: which models and textures every map uses, so that only those are read while you are in the menu.

  python tools/make_needs.py
"""
import glob, json, os, re

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
read = lambda files: "\n".join(open(f, encoding="utf-8").read() for f in files)
props = {os.path.basename(f)[:-4] for f in glob.glob("props/*.glb")}
walls = {os.path.basename(f)[:-4] for f in glob.glob("textures/*.glb")}


def used(files):
    words = set(re.findall(r'"([A-Za-z0-9_]+)"', read(files)))
    return {f"props/{n}.glb" for n in words & props} | {f"textures/{n}.glb" for n in words & walls}


parts = {"television": "television_02", "radio(": "boombox", "stove(": "electric_stove", "basin(": "ornate_mirror_01", '"hang"': "hanging_industrial_lamp"}
town = used(["town.gd"] + glob.glob("rooms/*.gd"))
out = {"town": sorted(town), "night": sorted(town)}
for name in ("hospital", "subway", "mall", "factory"):
    text = read([f"maps/{name}.gd"])
    out[name] = sorted(used([f"maps/{name}.gd"]) | {f"props/{p}.glb" for k, p in parts.items() if k in text})
json.dump(out, open("maps/needs.json", "w"), indent=1)
print({k: len(v) for k, v in out.items()})
