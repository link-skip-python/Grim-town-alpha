"""python tools/online_test.py <godot console exe> web|lan: a host, and friends joining it (web: through Cloudflare itself)."""
import re, subprocess, sys, tempfile, time
def run(*a):
    log = tempfile.TemporaryFile("w+", encoding="utf-8", errors="replace")     # a file: a full pipe would stop the game
    return subprocess.Popen([sys.argv[1], "--headless", "--path", ".", "res://tools/online_test.tscn", "--", *a], stdout=log, stderr=subprocess.STDOUT), log
def text(p): p[1].seek(0); return p[1].read()
def said(p):
    p[0].wait(timeout=60)
    return [l.strip() for l in text(p).splitlines() if re.match("RESULT|CODE|SCRIPT ERROR|.*Parse Error", l)]
t = time.time(); h = run("host", sys.argv[2])
if sys.argv[2] == "web":
    while not (code := re.search(r"CODE ([a-z0-9-]+) ", text(h))) and time.time() - t < 30: time.sleep(0.3)
    if not code: sys.exit(("no code", said(h)))
    print("code ready after %.0f s" % (time.time() - t))
    tries = [("by code", code[1], "abc"), ("wrong password", code[1], "no"), ("found on the network", "find", "abc"), ("code that is nobody's", "zz-no-such-game-here", "abc")]
else:
    time.sleep(4); tries = [("by address", "127.0.0.1", "abc"), ("found on the network", "find", "abc")]
for n, p in [(n, run("join", a, w)) for n, a, w in tries]: print(n, said(p), flush=True)
print("host", said(h))
