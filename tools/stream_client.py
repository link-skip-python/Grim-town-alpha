"""Plays as the phone for tools/stream_test: loads the page, opens the WebSocket, walks, looks, shoots.
  python tools/stream_client.py <folder that gets code.txt>"""
import json, os, socket, struct, sys, time

folder = sys.argv[1]
while not os.path.exists(os.path.join(folder, "code.txt")):
    time.sleep(0.5)
time.sleep(1)
code = open(os.path.join(folder, "code.txt")).read().strip()

s = socket.create_connection(("127.0.0.1", 8765))
s.sendall(b"GET /?k=" + code.encode() + b" HTTP/1.1\r\nHost: x\r\n\r\n")
page = b""
while True:
    d = s.recv(65536)
    if not d:
        break
    page += d
print("page", len(page), page[:15], b"GRIMTOWN" in page)

UPGRADE = b" HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\n\r\n"
bad = socket.create_connection(("127.0.0.1", 8765))
bad.sendall(b"GET /ws?k=WRONG" + UPGRADE)
print("wrong code ->", bad.recv(100).split(b"\r\n")[0])

s = socket.create_connection(("127.0.0.1", 8765))
s.sendall(b"GET /ws?k=" + code.encode() + UPGRADE)
head = b""
while b"\r\n\r\n" not in head:
    head += s.recv(1)
print(head.split(b"\r\n")[0], "accept ok:", b"s3pPLMBiTxaQ9kYGzzhZRbK+xOo=" in head)


def send(o):
    data = json.dumps(o).encode()
    mask = os.urandom(4)
    hdr = bytes([0x81, 0x80 | len(data)]) if len(data) < 126 else bytes([0x81, 0x80 | 126]) + struct.pack(">H", len(data))
    s.sendall(hdr + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))


s.settimeout(0.05)
buf, pics, sounds = b"", 0, 0
plan = [(0.5, {"t": "sticks", "lx": 0, "ly": -1, "rx": 0, "ry": 0})] + [(0.6 + i * 0.033, {"t": "look", "dx": 12, "dy": 0}) for i in range(30)] + [(2.5, {"t": "sticks", "lx": 0, "ly": 0, "rx": 0, "ry": 0}),
        (3.0, {"t": "btn", "b": "rt", "d": True}), (3.2, {"t": "btn", "b": "rt", "d": False}),
        (3.5, {"t": "btn", "b": "a", "d": True}), (3.7, {"t": "btn", "b": "a", "d": False})]
start = time.time()
while time.time() - start < 6:
    while plan and time.time() - start > plan[0][0]:
        send(plan.pop(0)[1])
    try:
        buf += s.recv(1 << 20)
    except socket.timeout:
        pass
    while len(buf) >= 2:
        n, at = buf[1] & 127, 2
        if n == 126:
            n, at = struct.unpack(">H", buf[2:4])[0], 4
        elif n == 127:
            n, at = struct.unpack(">Q", buf[2:10])[0], 10
        if len(buf) < at + n:
            break
        msg, buf = buf[at:at + n], buf[at + n:]
        if msg[:1] == b"\x01":
            pics += 1
            send({"t": "ok"})
            if pics == 1:
                open(os.path.join(folder, "frame.jpg"), "wb").write(msg[1:])
        elif msg[:1] == b"\x02":
            sounds += 1
print("pictures", pics, "sound chunks", sounds, "seconds", round(time.time() - start, 1))
open(os.path.join(folder, "client_done.txt"), "w").write("1")
