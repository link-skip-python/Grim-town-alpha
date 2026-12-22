"""Builds people/moves.json + moves.bin from Easy3D's motion library: ways to walk, run, limp, crawl, wait and
work that everybody can do (the bones have no rotation of their own at rest, so the same turns fit every person).

  <easy3d>/.venv/Scripts/python.exe tools/export_moves.py <easy3d folder>
"""
import json, os, sys
from array import array

from export_people import H, OUT, gl, glq, make_loop, mocap, one_shot, part, rocketbox

# name: (clip, kind, shortest, longest) or (clip, "once", start, end)
MOVES = {
    "dance": ("93_03", "loop", 3, 9),
    "walk_slow": ("91_10", "go", .9, 1.7), "walk_lavish": ("91_11", "go", .9, 1.6), "walk_sad": ("91_13", "go", .9, 1.8),
    "walk_quick": ("91_17", "go", .7, 1.3), "walk_careful": ("91_18", "go", .9, 1.8), "walk_shy": ("91_20", "go", .8, 1.6),
    "walk_casual": ("91_22", "go", .7, 1.4), "walk_cool": ("91_23", "go", .9, 1.7), "walk_macho": ("91_33", "go", .9, 1.6),
    "walk_graceful": ("137_24", "go", .8, 1.6), "walk_old": ("137_33", "go", .8, 1.9), "walk_teen": ("137_20", "go", .8, 1.6),
    "walk_stern": ("104_28", "go", .8, 1.5), "walk_strong": ("137_42", "go", .8, 1.6), "walk_plain": ("137_29", "go", .8, 1.5),
    "run_a": ("09_05", "go", .5, .95), "run_b": ("143_42", "go", .5, .95), "run_c": ("141_34", "go", .5, .95), "run_d": ("16_35", "go", .5, .95),
    "run_scared": ("77_10", "go", .5, 1.1),
    # the dead walking (zombies.gd)
    "zombie_a": ("104_41", "go", .8, 2.2), "zombie_b": ("120_22", "go", .8, 2.2), "zombie_c": ("20_08", "go", .8, 2.2),
    "zombie_d": ("104_42", "go", .8, 2.2), "drunk_a": ("91_09", "go", .8, 2.0), "drunk_b": ("137_16", "go", .8, 2.0),
    "limp": ("91_24", "go", .8, 1.9), "drag_leg": ("91_25", "go", .8, 2.0), "hold_belly": ("91_26", "go", .8, 1.9),
    "crawl": ("111_03", "go", 1.3, 3.2), "sneak": ("136_09", "go", .8, 1.8),
    "phone": ("79_36", "loop", 2, 6), "phone_b": ("80_25", "loop", 2, 6), "drink": ("79_41", "loop", 2, 7), "eat": ("79_15", "loop", 2, 7),
    "sweep": ("13_23", "loop", 2, 6), "mop": ("14_13", "loop", 2, 6), "window": ("79_44", "loop", 2, 6), "cry": ("79_72", "loop", 2, 6),
    "scared": ("79_73", "loop", 2, 6), "kneel": ("139_06", "loop", 2, 6), "look": ("77_01", "loop", 3, 8), "wait": ("40_10", "loop", 3, 9),
    "buy": ("79_16", "loop", 2, 6), "type": ("79_85", "loop", 2, 6), "sit": ("114_05", "loop", 2, 7), "sit_b": ("13_04", "loop", 2, 7),
    "flinch": ("77_09", "once", 1.75, 4.3), "walk_scared": ("105_32", "go", .9, 1.8),
    "cold": ("79_68", "loop", 2, 6), "laugh": ("79_70", "loop", 2, 6), "upset": ("79_74", "loop", 2, 6),
    # everyday things to do (people/acts.gd)
    "stretch": ("77_21", "loop", 2, 6), "smoke": ("80_28", "loop", 2, 7), "chug": ("79_33", "loop", 2, 6), "soda": ("13_09", "loop", 2, 6),
    "film": ("79_78", "loop", 2, 6), "dial": ("79_37", "loop", 2, 6), "headphones": ("79_79", "loop", 2, 6), "scroll": ("79_80", "loop", 2, 6),
    "comb": ("79_84", "loop", 2, 6), "happy": ("79_69", "loop", 2, 6), "sad": ("79_71", "loop", 2, 6), "cheer": ("80_43", "loop", 2, 6),
    "argue": ("80_48", "loop", 2, 6), "quarrel": ("18_10", "loop", 2, 6), "explain": ("18_08", "loop", 2, 6), "handshake": ("80_01", "loop", 2, 5),
    "point": ("13_27", "loop", 2, 6), "traffic": ("13_26", "loop", 2, 6), "exercise": ("13_29", "loop", 2, 7), "shadowbox": ("13_17", "loop", 2, 6),
    "taichi": ("12_04", "loop", 3, 9), "dig": ("79_04", "loop", 2, 6), "rake": ("79_87", "loop", 2, 6), "plant": ("79_27", "loop", 2, 6),
    "paint": ("79_43", "loop", 2, 6), "chalk": ("79_31", "loop", 2, 6), "swat": ("79_88", "loop", 1.5, 5), "fish": ("79_34", "loop", 2, 7),
    "sew": ("79_05", "loop", 2, 6), "chop": ("79_01", "loop", 2, 6), "pickup": ("80_08", "loop", 2, 5), "search": ("77_06", "loop", 2, 6),
    "poke": ("77_07", "loop", 2, 6), "inspect": ("77_08", "loop", 2, 6), "wait_b": ("40_11", "loop", 3, 9), "torch": ("77_05", "loop", 3, 8),
    "stand": ("77_02", "loop", 3, 8), "guard": ("76_04", "loop", 2, 5), "ready": ("77_03", "loop", 2, 5), "water": ("79_38", "loop", 2, 6),
    "martini": ("79_39", "loop", 2, 6), "flex": ("79_94", "loop", 2, 5), "weights": ("79_93", "loop", 2, 6), "freeze": ("80_41", "loop", 2, 6),
    "cry_b": ("80_45", "loop", 2, 6), "vacuum": ("79_77", "loop", 2, 6), "teeth": ("79_81", "loop", 2, 6), "shave": ("79_83", "loop", 2, 6),
    "coffee": ("80_31", "loop", 2, 6), "tv": ("79_75", "loop", 2, 6), "teach": ("80_14", "loop", 2, 6), "box_carry": ("79_25", "loop", 2, 6),
    "drums": ("79_18", "loop", 2, 6), "violin": ("79_17", "loop", 2, 6), "piano": ("79_19", "loop", 2, 6), "soup": ("79_42", "loop", 2, 6),
    "batter": ("79_13", "loop", 2, 6), "bread": ("79_09", "loop", 2, 6), "picture": ("79_20", "loop", 2, 6), "deodorant": ("79_82", "loop", 2, 5),
    # in danger
    "punch": ("02_05", "loop", 1, 3), "kick": ("74_03", "loop", 1.2, 3), "throw": ("33_01", "loop", 2, 5), "threaten": ("22_20", "loop", 2, 5),
    "creep": ("77_29", "go", .8, 1.8), "search_walk": ("77_25", "go", .8, 1.8),
}


def moving(c, low=False):
    """The longest stretch in which somebody really walks (and is down on the ground, for crawling)."""
    f = int(c.fps / 2)
    pace = [((c.roots[min(i + f, c.frames - 1)][0] - c.roots[max(i - f, 0)][0]) ** 2 +
             (c.roots[min(i + f, c.frames - 1)][1] - c.roots[max(i - f, 0)][1]) ** 2) ** .5 for i in range(c.frames)]
    usual = sorted(pace)[int(len(pace) * .75)]
    best, start = (0, 0), None
    for i in range(c.frames + 1):
        ok = i < c.frames and pace[i] > usual * .6 and (not low or c.roots[i][2] < -.35)
        if ok and start is None:
            start = i
        if not ok and start is not None:
            best, start = max(best, (i - start, start)), None
    return mocap.Clip(c.fps, c.quats[best[1]:sum(best)], c.roots[best[1]:sum(best)])


body = rocketbox.load("Male_Adult_05")
rig = H.rig(body.height, 1.0, body)
data, head = array("h"), {}
for name, (clip, kind, a, b) in MOVES.items():
    try:
        c = mocap.clip_for(clip, rig)
        if kind == "go":
            c = moving(c, name == "crawl")
        fps, quats, roots, speed = one_shot(c, a, b) if kind == "once" else make_loop(c, a, b, kind == "go")
    except Exception as e:
        print("!!", name, clip, e)
        continue
    step = max(1, round(fps / 20))
    last = len(quats) - 1
    keep = list(range(0, last, step)) + [last]
    head[name] = {"at": len(data), "keys": [round(i / fps, 4) for i in keep], "speed": round(speed, 3), "loop": kind != "once"}
    for i in keep:
        data.extend(round(v * 8000) for v in gl(roots[i]))
        for q in quats[i]:
            q = glq(q)
            data.extend(round(v * 32767) for v in q)
    print(name, clip, round(last / fps, 2), "s", round(speed, 2), "m/s", "hips", round(min(r[2] for r in roots), 2), flush=True)
json.dump({"bones": [n.replace(".", "_") for n in H.BONES], "moves": head}, open(os.path.join(OUT, "moves.json"), "w"), separators=(",", ":"))
data.tofile(open(os.path.join(OUT, "moves.bin"), "wb"))
print(len(data) * 2 // 1024, "KB")
