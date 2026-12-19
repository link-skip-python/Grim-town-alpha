"""The colour pictures inside the library's models say "sRGB", and Godot's glTF import then makes them linear and
saves them as if they were not: everything came out far too dark. Calling them linear keeps the numbers as they are.
Changes one byte per colour picture; run Godot's import afterwards, which writes the pictures beside the model again.

    python tools/fix_dark_pictures.py <models...>       (does nothing the second time)"""
import json, os, struct, sys

for path in sys.argv[1:]:
    d = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    source = lambda t: j["textures"][t].get("source", next((e["source"] for e in j["textures"][t].get("extensions", {}).values()), None))
    colour = set()
    for m in j.get("materials", []):
        for t in (m.get("pbrMetallicRoughness", {}).get("baseColorTexture"), m.get("emissiveTexture")):
            if t:
                colour.add(source(t["index"]))
    done = 0
    for i in colour:
        if j["images"][i].get("mimeType") != "image/ktx2":
            continue
        at = 28 + n + j["bufferViews"][j["images"][i]["bufferView"]].get("byteOffset", 0)
        assert d[at:at + 7] == b"\xabKTX 20", path
        flag = at + struct.unpack("<I", d[at + 48:at + 52])[0] + 4 + 8 + 2
        if d[flag] == 2:
            d[flag] = 1
            done += 1
    if done:
        open(path, "wb").write(d)
    print(os.path.basename(path), done)
