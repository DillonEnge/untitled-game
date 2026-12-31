extends SceneTree

# Run with launcher/test.sh, which serves the made-up releases.

var _bad := 0
var up: Updates
var game: Dictionary = Updates.GAMES[0]


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	_bad += 0 if ok else 1


func _run() -> void:
	await process_frame
	up = Updates.new()
	root.add_child(up)
	var base := up.api

	_check(Updates.newer("v0.10.0", "v0.9.9", "v") and not Updates.newer("v1.0.0", "v1.0.0", "v") and not Updates.newer("v1.0.0", "v1.0.1", "v"), "versions compare as numbers")
	_check(Updates.version("launcher-v1.2.3", "v").is_empty() and Updates.version("v1.2", "v").is_empty() and Updates.version("v1.2.x", "v").is_empty(), "other tags are no version")

	up.api = base + "/one.json"
	var found: Array = await up.releases()
	var first := Updates.newest(found, game)
	_check(first.get("tag") == "v0.1.0", "drafts, prereleases and releases without their file do not count: %s" % first.get("tag"))
	_check(Updates.newest(found, Updates.LAUNCHER).get("tag") == "launcher-v1.0.0", "the launcher has tags of its own")
	_check(up.installed(game) == "", "nothing is installed yet")
	_check(await up.install(game, first) and up.installed(game) == "v0.1.0", "it installs: %s" % up.error)
	_check(FileAccess.get_file_as_string(up.program(game, "v0.1.0")) == "game v0.1.0" and FileAccess.file_exists(up.folder(game).path_join("v0.1.0/purr/game.dll")), "with its folders, also from a zip with backslashes")

	up.api = base + "/two.json"
	found = await up.releases()
	var second := Updates.newest(found, game)
	_check(second.get("tag") == "v0.2.0" and Updates.newer(second.tag, up.installed(game), game.tag), "it finds the new version")

	var broken := second.duplicate()
	broken.sha256 = "0".repeat(64)
	_check(not await up.install(game, broken) and up.installed(game) == "v0.1.0", "a damaged download changes nothing: %s" % up.error)
	for name: String in ["bad", "evil"]:
		broken = Updates.newest(found, {"tag": name + "-v", "asset": name + ".zip"})
		broken.tag = "v0.3.0"
		_check(not await up.install(game, broken) and up.installed(game) == "v0.1.0", "neither does a %s zip: %s" % [name, up.error])
	_check(not FileAccess.file_exists(up.home.path_join("evil.txt")) and not FileAccess.file_exists(up.folder(game).path_join("evil.txt")), "nothing lands outside of the folder")
	broken = second.duplicate()
	broken.url += ".gone"
	_check(not await up.install(game, broken) and up.error.contains("404"), "a missing file is told: %s" % up.error)

	_check(await up.install(game, second) and up.installed(game) == "v0.2.0", "it updates: %s" % up.error)
	_check(Array(DirAccess.get_directories_at(up.folder(game))) == ["v0.2.0"] and Array(DirAccess.get_files_at(up.folder(game))) == ["installed.json"], "and leaves only the new version")

	up.api = "http://127.0.0.1:1/none.json"
	_check(await up.releases() == null and up.error == "No connection." and up.installed(game) == "v0.2.0", "without a connection the game is still there")

	var download := up.home.path_join("from-the-browser.exe")
	_put(download, "launcher 1")
	_check(up.settle(download, "launcher-v1.0.0") and FileAccess.get_file_as_string(up.launcher()) == "launcher 1", "a downloaded launcher moves in")
	_put(download, "launcher 0")
	_check(up.settle(download, "launcher-v0.9.0") and FileAccess.get_file_as_string(up.launcher()) == "launcher 1", "an older one does not replace it")
	var next := Updates.newest(found, Updates.LAUNCHER)
	_check(await up.update_launcher(next) and FileAccess.get_file_as_string(up.launcher()) == "launcher 2" and FileAccess.get_file_as_string(up.launcher() + ".old") == "launcher 1", "it replaces itself: %s" % up.error)
	_check(not up.swap(up.home.path_join("missing")) and FileAccess.get_file_as_string(up.launcher()) == "launcher 2", "a failed swap puts the old one back")
	print("LAUNCHER ", "PASS" if _bad == 0 else "FAIL")
	quit(1 if _bad else 0)


func _put(path: String, what: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(what)
	file.close()
