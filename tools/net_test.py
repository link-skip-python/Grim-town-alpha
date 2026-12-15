"""Runs tools/net_test.tscn as 2 or 3 players on this PC and compares what each of them saw.

  python tools/net_test.py <godot console exe> <output folder> [respawn|revive] [players]
"""
import glob, json, math, os, subprocess, sys, time

godot, out = sys.argv[1], os.path.abspath(sys.argv[2])
rule = sys.argv[3] if len(sys.argv) > 3 else "respawn"
count = int(sys.argv[4]) if len(sys.argv) > 4 else 2
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.makedirs(out, exist_ok=True)
for f in glob.glob(out + "/*.j*"):
    os.remove(f)
env = dict(os.environ, APPDATA=os.path.join(out, "appdata"))       # leave the player's own settings alone
os.makedirs(env["APPDATA"], exist_ok=True)
roles = ["host", "ann", "bob"][:count]
runs = []
for role in roles:
    log = open(f"{out}/{role}.log", "w", encoding="utf-8")
    runs.append(subprocess.Popen([godot, "--path", root, "res://tools/net_test.tscn", "--", out, role, str(count), rule], stdout=log, stderr=log, env=env))
    time.sleep(1)
end = time.time() + 150
for role, run in zip(roles, runs):
    try:
        print(role, "exit", run.wait(max(1, end - time.time())))
    except subprocess.TimeoutExpired:
        run.kill()
        print(role, "TIMED OUT")
for role in roles:
    seen = set()
    print("==", role)
    for line in open(f"{out}/{role}.log", encoding="utf-8", errors="replace"):
        if line.strip() and line not in seen and not any(s in line for s in ("BUG: Unref", "string_name.cpp", "leaked", "PagedAlloc", "Godot Engine", "Vulkan")):
            seen.add(line)
            print("  ", line.rstrip()[:400])
for f in sorted(glob.glob(out + "/host_*.json"), key=os.path.getmtime):
    what = os.path.basename(f)[5:-5]
    a = json.load(open(f))
    for role in roles[1:]:
        try:
            b = json.load(open(f"{out}/{role}_{what}.json"))
        except OSError:
            continue
        d = lambda k, limp: max([math.dist(p[k], b["people"][i][k]) for i, p in a["people"].items() if i in b["people"] and p["limp"] == limp] or [0])
        same = lambda k: sum(p[k] != b["people"][i][k] for i, p in a["people"].items())
        print(f"{what:9} {role}: walking off by {d('at', False):.2f} m, lying: hips {d('hips', True):.3f} head {d('head', True):.3f} foot {d('foot', True):.3f}",
              f"| differ: limp {same('limp')} state {same('state')} wounds {same('wounds')} cut {same('cut')}",
              "| pieces", len(a["pieces"]), len(b["pieces"]), "off by", round(max([math.dist(x, b["pieces"][n]) for n, x in a["pieces"].items() if n in b["pieces"]] or [0]), 3))
