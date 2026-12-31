#!/usr/bin/env bash
# Tests the launcher against made-up releases on this machine. Needs godot and python3.
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
port="${PORT:-47391}"
trap 'kill "$server" 2>/dev/null || true; rm -rf "$work"' EXIT
mkdir "$work/www" "$work/home"
python3 - "$work/www" "$port" <<'PY'
import hashlib, io, json, sys, zipfile
www, port = sys.argv[1:]

def pack(files):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w") as z:
        for name, text in files.items():
            info = zipfile.ZipInfo("x")
            info.filename = name
            z.writestr(info, text)
    return out.getvalue()

def release(tag, name=None, data=b"", **more):
    assets = []
    if name:
        open(f"{www}/{tag}-{name}", "wb").write(data)
        assets = [{"name": name, "size": len(data), "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
            "browser_download_url": f"http://127.0.0.1:{port}/{tag}-{name}"}]
    return {"tag_name": tag, "body": "Notes of " + tag, "draft": False, "prerelease": False, "assets": assets, **more}

def game(tag, **more):
    return release(tag, f"OilAndIron-windows-x64-{tag}.zip", pack({"OilAndIron.exe": "game " + tag, "purr\\game.dll": "dll"}), **more)

one = [release("v0.4.0"), game("v0.3.0", prerelease=True), game("v0.2.5", draft=True), game("v0.1.0"), game("v0.0.9"),
    release("launcher-v1.0.0", "EngehostGames.exe", b"launcher 1")]
two = [game("v0.2.0"), release("launcher-v1.10.0", "EngehostGames.exe", b"launcher 2"), release("bad-v0.0.1", "bad.zip", b"no zip at all"),
    release("evil-v0.0.1", "evil.zip", pack({"OilAndIron.exe": "x", "../../evil.txt": "x"}))] + one
json.dump(one, open(www + "/one.json", "w"))
json.dump(two, open(www + "/two.json", "w"))
PY
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$work/www" >/dev/null 2>&1 &
server=$!
sleep 1
godot --headless --path . --import >/dev/null 2>&1
timeout 30 godot --headless --path . --script res://test.gd -- --home="$work/home" --api="http://127.0.0.1:$port"
