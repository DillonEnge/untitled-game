class_name Updates
extends Node

# Finds releases on GitHub, and downloads, checks and installs them. LAUNCHER_PLAN.md says why things are where they are.

signal progress(done: int, total: int)

const API := "https://api.github.com/repos/DillonEnge/untitled-game/releases?per_page=100"
const LAUNCHER := {"id": "launcher", "tag": "launcher-v", "asset": "EngehostGames.exe"}
# A game more is an entry more. %s in the asset is the tag of the release.
const GAMES: Array[Dictionary] = [{
	"id": "oil-and-iron",
	"name": "Oil and Iron",
	"about": "Two players, one table under glass. Order your robots from above, or step into one of them.",
	"tag": "v",
	"asset": "OilAndIron-windows-x64-%s.zip",
	"run": "OilAndIron.exe",
	"picture": "res://oil-and-iron.webp",
}]

# Both can be replaced on the command line, for tests: -- --home=FOLDER --api=URL
var home := ""
var api := API
var error := ""


func _init() -> void:
	var local := OS.get_environment("LOCALAPPDATA")
	home = (local.replace("\\", "/") if local != "" else OS.get_data_dir()).path_join("Engehost Games")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--home="):
			home = arg.trim_prefix("--home=").replace("\\", "/")
		elif arg.begins_with("--api="):
			api = arg.trim_prefix("--api=")


# "launcher-v1.2.3" with the prefix "launcher-v" is [1, 2, 3]. Anything else is empty.
static func version(tag: String, prefix: String) -> Array[int]:
	var out: Array[int] = []
	var parts := tag.trim_prefix(prefix).split(".")
	if not tag.begins_with(prefix) or parts.size() != 3:
		return out
	for part in parts:
		if part == "" or part.length() > 6 or not Array(part.split("")).all(func(c: String) -> bool: return c >= "0" and c <= "9"):
			return []
		out.append(int(part))
	return out


static func newer(tag: String, than: String, prefix: String) -> bool:
	var a := version(tag, prefix)
	var b := version(than, prefix)
	# Arrays compare entry by entry.
	return not a.is_empty() and (b.is_empty() or a > b)


# The newest release of this program that has its file, as {tag, notes, url, size, sha256}. Empty for none.
static func newest(releases: Array, program: Dictionary) -> Dictionary:
	var best := {}
	for release: Variant in releases:
		if not release is Dictionary or release.get("draft", false) or release.get("prerelease", false):
			continue
		var tag := str(release.get("tag_name", ""))
		if not newer(tag, best.get("tag", ""), program.tag):
			continue
		var file: String = program.asset.replace("%s", tag)
		for asset: Dictionary in release.get("assets", []):
			var digest := str(asset.get("digest", ""))
			if asset.get("name") == file and asset.get("state", "uploaded") == "uploaded" and digest.begins_with("sha256:"):
				best = {"tag": tag, "notes": str(release.get("body") if release.get("body") != null else ""), "url": str(asset.browser_download_url), "size": int(asset.size), "sha256": digest.trim_prefix("sha256:")}
	return best


# All releases, or null without an answer. error then says why.
func releases() -> Variant:
	var answer := await _request(api, "")
	if answer.is_empty():
		return null
	var parsed: Variant = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8())
	if not parsed is Array:
		error = "GitHub sent something unreadable."
		return null
	return parsed


# Downloads and checks one file. False leaves nothing behind.
func download(release: Dictionary, to: String) -> bool:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var answer := await _request(release.url, to, release.size)
	if answer.is_empty():
		DirAccess.remove_absolute(to)
		return false
	var sum: String = await _sum(to)
	if sum != release.sha256:
		error = "The download is damaged. Try again."
		DirAccess.remove_absolute(to)
		return false
	return true


func folder(game: Dictionary) -> String:
	return home.path_join(game.id)


# The tag of the installed version, or "" for none.
func installed(game: Dictionary) -> String:
	var tag := str(_read(folder(game).path_join("installed.json")).get("tag", ""))
	return tag if not version(tag, game.tag).is_empty() and FileAccess.file_exists(program(game, tag)) else ""


func program(game: Dictionary, tag: String) -> String:
	return folder(game).path_join(tag).path_join(game.run)


# The old version stays in use until the new one is complete.
func install(game: Dictionary, release: Dictionary) -> bool:
	var dir := folder(game)
	var zip := dir.path_join("download.part")
	if not await download(release, zip):
		return false
	var fresh := dir.path_join(release.tag + ".part")
	_clear(fresh)
	var worked: bool = await _apart(func() -> bool: return unpack(zip, fresh))
	DirAccess.remove_absolute(zip)
	if not worked or not FileAccess.file_exists(fresh.path_join(game.run)):
		error = "The download could not be unpacked. Is the disk full?"
		_clear(fresh)
		return false
	_clear(dir.path_join(release.tag))
	if DirAccess.rename_absolute(fresh, dir.path_join(release.tag)) != OK or not _write(dir.path_join("installed.json"), {"tag": release.tag}):
		error = "The new version could not be put in place. Is the game still running?"
		return false
	tidy(game)
	return true


# Removes versions that are not in use any more. One that still runs keeps its program locked, and stays whole until next time.
func tidy(game: Dictionary) -> void:
	var now := installed(game)
	for dir in DirAccess.get_directories_at(folder(game)):
		if now == "" or dir == now or version(dir.trim_suffix(".part"), game.tag).is_empty():
			continue
		var old := folder(game).path_join(dir)
		if not FileAccess.file_exists(old.path_join(game.run)) or DirAccess.remove_absolute(old.path_join(game.run)) == OK:
			_clear(old)


static func unpack(zip: String, to: String) -> bool:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return false
	for entry in reader.get_files():
		var path := entry.replace("\\", "/")
		# Nothing may land outside of the folder.
		if path.begins_with("/") or path.contains(":") or ".." in path.split("/"):
			return false
		var out := to.path_join(path)
		if path.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(out)
			continue
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var file := FileAccess.open(out, FileAccess.WRITE)
		if file == null or not file.store_buffer(reader.read_file(entry)):
			return false
		file.close()
	return true


func launcher() -> String:
	return home.path_join(LAUNCHER.asset)


# Puts a checked launcher where the old one is. Windows does not let a running program be replaced, but it can be renamed.
func swap(fresh: String) -> bool:
	var at := launcher()
	var old := at + ".old"
	DirAccess.remove_absolute(old)
	if FileAccess.file_exists(at) and DirAccess.rename_absolute(at, old) != OK:
		error = "The launcher could not be replaced. It will try again at the next start."
		return false
	if DirAccess.rename_absolute(fresh, at) != OK:
		DirAccess.rename_absolute(old, at)
		error = "The launcher could not be replaced. It will try again at the next start."
		return false
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(at, 0x1ed)
	return true


func update_launcher(release: Dictionary) -> bool:
	return await download(release, launcher() + ".part") and swap(launcher() + ".part")


# Copies a launcher that was started from somewhere else, like the downloads folder, to its own folder. A newer one there stays.
func settle(me: String, tag: String) -> bool:
	var there := str(_read(home.path_join("launcher.json")).get("tag", ""))
	if FileAccess.file_exists(launcher()) and not newer(tag, there, LAUNCHER.tag):
		return true
	DirAccess.make_dir_recursive_absolute(home)
	return DirAccess.copy_absolute(me, launcher() + ".part") == OK and swap(launcher() + ".part") and note_launcher(tag)


func note_launcher(tag: String) -> bool:
	return _write(home.path_join("launcher.json"), {"tag": tag})


func shortcut() -> void:
	var link := OS.get_environment("APPDATA").path_join("Microsoft/Windows/Start Menu/Programs/Engehost Games.lnk")
	if OS.get_name() != "Windows" or FileAccess.file_exists(link):
		return
	var quote := func(path: String) -> String: return "'" + path.replace("/", "\\").replace("'", "''") + "'"
	OS.create_process("powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", "$s=(New-Object -ComObject WScript.Shell).CreateShortcut(%s);$s.TargetPath=%s;$s.Save()" % [quote.call(link), quote.call(launcher())]])


# [result, code, headers, body], or empty.
func _request(url: String, to: String, size := 0) -> Array:
	error = ""
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_file = to
	# A download may take long, an answer may not.
	http.timeout = 0.0 if to != "" else 15.0
	add_child(http)
	var answer := []
	http.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void: answer.assign([result, code, headers, body]))
	if http.request(url, ["Accept: application/vnd.github+json" if to == "" else "Accept: application/octet-stream", "User-Agent: Engehost-Games"]) != OK:
		http.queue_free()
		error = "No connection."
		return []
	var last := 0
	var since := Time.get_ticks_msec()
	while answer.is_empty():
		await get_tree().create_timer(0.1).timeout
		if to == "":
			continue
		var done := http.get_downloaded_bytes()
		if done != last:
			last = done
			since = Time.get_ticks_msec()
			progress.emit(done, size)
		elif Time.get_ticks_msec() - since > 30000:
			http.cancel_request()
			answer = [HTTPRequest.RESULT_TIMEOUT, 0, [], PackedByteArray()]
	# The file is still open until this node is gone.
	http.free()
	if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
		return answer
	if answer[0] in [HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN, HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR]:
		error = "The download could not be saved. Is the disk full?"
	elif answer[1] in [403, 429]:
		error = "GitHub takes no more questions for now. Try again in an hour."
	elif answer[1] != 0:
		error = "GitHub answered %d." % answer[1]
	else:
		error = "No connection."
	return []


func _sum(path: String) -> String:
	return await _apart(func() -> String: return FileAccess.get_sha256(path))


# Runs something slow without stopping the window.
func _apart(work: Callable) -> Variant:
	var thread := Thread.new()
	thread.start(work)
	while thread.is_alive():
		await get_tree().process_frame
	return thread.wait_to_finish()


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}


# In one go, so that a power cut leaves the old file or the new one.
static func _write(path: String, what: Dictionary) -> bool:
	var file := FileAccess.open(path + ".part", FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(what)):
		return false
	file.close()
	return DirAccess.rename_absolute(path + ".part", path) == OK


static func _clear(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		_clear(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
