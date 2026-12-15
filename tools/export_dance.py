"""Builds people/dance.json from Easy3D's motion library: a dance that everybody can do (the bones have
no rotation of their own at rest, so the same turns fit every person).

  <easy3d>/.venv/Scripts/python.exe tools/export_dance.py <easy3d folder> [clip]
"""
import json, os, sys

from export_people import H, OUT, gl, glq, make_loop, mocap, rocketbox

CLIP = sys.argv[2] if len(sys.argv) > 2 else "93_03"
body = rocketbox.load("Male_Adult_05")
rig = H.rig(body.height, 1.0, body)
fps, quats, roots, _ = make_loop(mocap.clip_for(CLIP, rig), 3.0, 9.0, False)
step = max(1, round(fps / 30))
quats, roots = quats[::step], roots[::step]
drift = max(max(abs(r[0]), abs(r[1])) for r in roots)
json.dump({"fps": fps / step, "hips": [[round(c, 4) for c in gl(r)] for r in roots],
           "turns": {n.replace(".", "_"): [[round(c, 4) for c in glq(q[b])] for q in quats] for b, n in enumerate(H.BONES)}},
          open(os.path.join(OUT, "dance.json"), "w"), separators=(",", ":"))
print(CLIP, len(roots) * step / fps, "s, moves up to", round(drift, 2), "m from the middle")
