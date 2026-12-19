"""Builds the small Grimtown Setup, which downloads the game while it installs.

    python build_web.py <release file id> <sha256 of that file> <installed bytes> <out folder> <file name>

The key in download_key.txt goes in scrambled, with a new salt each time, and is unscrambled
in memory just before the download. That hides it from a search through the .exe, no more:
the installer holds all it takes to undo it, so the key must stay read-only for that one repo.
"""
import hashlib, os, secrets, subprocess, sys
from pathlib import Path

here = Path(__file__).parent
asset, sha, size, out, name = sys.argv[1:]
key = (here / "download_key.txt").read_text(encoding="utf-8-sig").strip()
if not key.startswith("github_pat_"):
    sys.exit("download_key.txt must hold a fine-grained key (github_pat_...)")
sha, salt = sha.lower(), secrets.token_hex(16)
stream = b"".join(hashlib.sha256(f"{salt}{i}{sha}".encode()).digest() for i in range(len(key) // 32 + 1))
cipher = bytes(a ^ b for a, b in zip(key.encode(), stream)).hex()
iscc = Path(os.environ["LOCALAPPDATA"]) / "Programs/Inno Setup 6/ISCC.exe"
subprocess.run([iscc, "/Q", f"/DAsset={asset}", f"/DSha={sha}", f"/DSize={size}", f"/DSalt={salt}", f"/DCipher={cipher}",
    f"/DOut={out}", f"/DName={name}", here / "grimtown_web.iss"], check=True)
made = Path(out) / f"{name}.exe"
data = made.read_bytes()
assert key.encode() not in data and key.encode("utf-16-le") not in data, "the key is readable in the .exe"
print(made, len(data), "bytes; key not readable in it")
