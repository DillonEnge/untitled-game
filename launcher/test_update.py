"""Runs a real, exported old launcher against made-up releases: python test_update.py OLD NEW VERSION_OF_NEW

It has to move from the downloads folder to its own, replace itself with NEW, and update an installed game. Then the new one has to start.
"""
import functools, hashlib, http.server, io, json, os, pathlib, shutil, subprocess, sys, tempfile, threading, time, zipfile

old, new, version = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3]
work = pathlib.Path(tempfile.mkdtemp())
www, home, down = work / "www", work / "Home of games", work / "downloads"
for folder in (www, home, down):
    folder.mkdir()


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(www)))
threading.Thread(target=server.serve_forever, daemon=True).start()
base = f"http://127.0.0.1:{server.server_port}/"


def release(tag, name, data):
    (www / name).write_bytes(data)
    return {"tag_name": tag, "body": "", "draft": False, "prerelease": False, "assets": [{"name": name, "size": len(data),
        "digest": "sha256:" + hashlib.sha256(data).hexdigest(), "browser_download_url": base + name}]}


game = io.BytesIO()
with zipfile.ZipFile(game, "w") as z:
    z.writestr("OilAndIron.exe", "new game")
    z.writestr("purr/game.dll", "dll")
(www / "releases.json").write_text(json.dumps([
    release("v0.2.0", "OilAndIron-windows-x64-v0.2.0.zip", game.getvalue()),
    release("launcher-v" + version, "EngehostGames.exe", new.read_bytes()),
]))
(home / "oil-and-iron/v0.1.0").mkdir(parents=True)
(home / "oil-and-iron/v0.1.0/OilAndIron.exe").write_text("old game")
(home / "oil-and-iron/installed.json").write_text('{"tag": "v0.1.0"}')


def start(program):
    subprocess.run([str(program), "--headless", "--", f"--home={home}", f"--api={base}releases.json", "--once"], timeout=90, check=False)


def tag(path):
    return json.loads(path.read_text())["tag"] if path.exists() else ""


def wait(what, ready):
    end = time.time() + 90
    while not ready():
        if time.time() > end:
            sys.exit(f"FAIL {what}: {sorted(str(p.relative_to(home)) for p in home.rglob('*'))}")
        time.sleep(0.5)
    print("ok  ", what, flush=True)


mine = home / "EngehostGames.exe"
shutil.copy(old, down / "EngehostGames (1).exe")
os.chmod(down / "EngehostGames (1).exe", 0o755)
start(down / "EngehostGames (1).exe")
wait("it moves to its own folder", mine.exists)
wait("it updates the game", lambda: tag(home / "oil-and-iron/installed.json") == "v0.2.0" and not (home / "oil-and-iron/v0.1.0").exists())
wait("it replaces itself", lambda: mine.exists() and mine.stat().st_size == new.stat().st_size and mine.read_bytes() == new.read_bytes())
time.sleep(3)
os.chmod(mine, 0o755)
start(mine)
wait("the new one runs and cleans up", lambda: tag(home / "launcher.json") == "launcher-v" + version and not mine.with_name("EngehostGames.exe.old").exists())
server.shutdown()
shutil.rmtree(work, ignore_errors=True)
print("UPDATE PASS")
