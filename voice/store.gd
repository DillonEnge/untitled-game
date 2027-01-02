class_name VoiceStore
extends Node

# The programs and models for spoken orders: 2.9 GB that only a desktop fetches, and only when its player asks. VOICE_PLAN.md has the why.

signal progress(done: int, total: int)

const LLAMA := "https://github.com/ggml-org/llama.cpp/releases/download/b13895/"
const SHERPA := "https://github.com/k2-fsa/sherpa-onnx/releases/download/"
# What is fetched, in this order. Archives are unpacked into the folder named in "to", and strip is how many folders they hold around that.
const FILES: Array[Dictionary] = [
	{"url": LLAMA + "llama-b13895-bin-win-vulkan-x64.zip", "size": 31271768, "sha256": "6ac73346eb5f5f1b561ea5e15e33f1db6199ea00d85c093d8ba399024a752c40", "to": "mind", "strip": 0},
	{"url": SHERPA + "v2.0.4/sherpa-onnx-v2.0.4-win-x64-shared-MT-Release-no-tts.tar.bz2", "size": 32427158, "sha256": "156c0bc9d11c2e487988af145b1884e52b407930e4fbe5f0ff16fb65c7a639a8", "to": "ears", "strip": 2},
	{"url": SHERPA + "asr-models/sherpa-onnx-moonshine-base-en-quantized-2026-02-27.tar.bz2", "size": 111266225, "sha256": "43232c1d13013d37317163baec3135bd771a186a4356f28c889bab453bb0e891", "to": "words", "strip": 1},
	{"url": "https://huggingface.co/unsloth/Qwen3.5-4B-GGUF/resolve/e87f176479d0855a907a41277aca2f8ee7a09523/Qwen3.5-4B-Q4_K_M.gguf", "size": 2740937888, "sha256": "00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4", "to": "mind.gguf", "strip": -1},
	# What was learned for this game, on top of that model. See tools/voice.
	{"url": "https://github.com/DillonEnge/untitled-game/releases/download/voice-orders-1/oil-and-iron-orders-1.gguf", "size": 42485376, "sha256": "779fb43ba1af81caa9d7d2c56c4092170f41f1f1ff21456d165f5841f2d6afd0", "to": "game.gguf", "strip": -1},
]
# A download goes on from the last whole piece.
const PIECE := 32 * 1024 * 1024
# Left free on the disk after all is unpacked.
const SPARE := 1024 * 1024 * 1024

# Both can be replaced, for tests and for work on other systems: -- --voice=FOLDER uses what lies there.
var home := ""
var files := FILES
var error := ""
var busy := false
# What is on the disk and whole, by the name in "to".
var _have := {}
var _stop := false


func _init() -> void:
	home = (OS.get_environment("LOCALAPPDATA").replace("\\", "/") if OS.has_environment("LOCALAPPDATA") else OS.get_data_dir()).path_join("Engehost Games/voice")
	var given := given_home()
	if given != "":
		home = given
	_have = _noted()


# A folder somebody filled by hand.
static func given_home() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--voice="):
			return arg.trim_prefix("--voice=").replace("\\", "/")
	return ""


# Only the exported game on a Windows desktop may fetch anything. The feature test can be replaced, for tests.
static func allowed(has: Callable = OS.has_feature) -> bool:
	return has.call("windows") and has.call("template") and not has.call("web") and not has.call("mobile")


func total() -> int:
	return files.reduce(func(sum: int, file: Dictionary) -> int: return sum + int(file.size), 0)


func whole() -> bool:
	return given_home() != "" or files.all(_has)


func _has(file: Dictionary) -> bool:
	return str(_have.get(file.to, "")) == file.sha256


func stop() -> void:
	_stop = true


# Fetches what is missing. False leaves what is whole so far, and the next call goes on from there.
func fetch(may: bool = allowed()) -> bool:
	error = ""
	if not may:
		error = "Spoken orders need the Windows game on a desktop."
		return false
	if busy:
		return false
	busy = true
	_stop = false
	var worked := await _fetch_all()
	busy = false
	return worked


func _fetch_all() -> bool:
	DirAccess.make_dir_recursive_absolute(home)
	var dir := DirAccess.open(home)
	var need := SPARE
	for file in files:
		if not _has(file):
			need += int(file.size) * (1 if file.strip < 0 else 4) - _size(home.path_join(file.to + ".part"))
	if dir == null or dir.get_space_left() < need:
		error = "Not enough room on the disk: %.1f GB needed." % (need / 1e9)
		return false
	var before := 0
	for file in files:
		if not _has(file) and not await _fetch(file, before):
			return false
		before += int(file.size)
		progress.emit(before, total())
	return true


func _fetch(file: Dictionary, before: int) -> bool:
	var part := home.path_join(file.to + ".part")
	while _size(part) < int(file.size):
		var from := _size(part)
		progress.emit(before + from, total())
		if _stop:
			error = "Stopped. It goes on from here."
			return false
		var piece := await _piece(file.url, from, mini(from + PIECE, file.size) - 1)
		if piece.is_empty():
			return false
		var out := FileAccess.open(part, FileAccess.READ_WRITE if from > 0 else FileAccess.WRITE)
		if out == null:
			error = "The download could not be saved."
			return false
		out.seek(from)
		if not out.store_buffer(piece):
			error = "The download could not be saved. Is the disk full?"
			return false
		out.close()
	var sum: String = await _apart(func() -> String: return FileAccess.get_sha256(part))
	if sum != file.sha256:
		DirAccess.remove_absolute(part)
		error = "The download is damaged. Try again."
		return false
	var to := home.path_join(file.to)
	if file.strip < 0:
		DirAccess.remove_absolute(to)
		if DirAccess.rename_absolute(part, to) != OK:
			error = "The download could not be put in place."
			return false
	elif not await _apart(_unpack.bind(part, to, int(file.strip))):
		error = "The download could not be unpacked."
		return false
	_have[file.to] = file.sha256
	var note := FileAccess.open(home.path_join("voice.json"), FileAccess.WRITE)
	return note != null and note.store_string(JSON.stringify(_have))


# Windows has its own tar since 2018. It reads zip as well, and lets nothing land outside of the folder.
static func _unpack(archive: String, to: String, strip: int) -> bool:
	_clear(to)
	DirAccess.make_dir_recursive_absolute(to)
	var tar := OS.get_environment("SYSTEMROOT").path_join("System32/tar.exe") if OS.get_name() == "Windows" else "tar"
	if OS.execute(tar, ["-xf", archive, "-C", to, "--strip-components=%d" % strip]) != 0:
		return false
	DirAccess.remove_absolute(archive)
	return true


# These bytes of a file, or nothing with the reason in error.
func _piece(url: String, from: int, to: int) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.use_threads = true
	http.timeout = 120.0
	add_child(http)
	if http.request(url, ["Range: bytes=%d-%d" % [from, to], "User-Agent: Engehost-Games"]) != OK:
		http.queue_free()
		error = "No connection."
		return PackedByteArray()
	var answer: Array = await http.request_completed
	http.queue_free()
	var body: PackedByteArray = answer[3]
	# A server that knows no ranges sends the whole file, which is right only for the first piece of a small one.
	if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] in [200, 206] and body.size() == to - from + 1:
		return body
	error = "No connection." if answer[1] == 0 else "The download failed: the server answered %d." % answer[1]
	return PackedByteArray()


# Takes all of it off the disk again.
func remove() -> void:
	if given_home() == "" and not busy:
		for file in files:
			_clear(home.path_join(file.to))
			DirAccess.remove_absolute(home.path_join(file.to))
			DirAccess.remove_absolute(home.path_join(file.to + ".part"))
		DirAccess.remove_absolute(home.path_join("voice.json"))
		_have = {}


func _noted() -> Dictionary:
	var path := home.path_join("voice.json")
	var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not found is Dictionary:
		return {}
	for to: String in found.keys():
		if not FileAccess.file_exists(home.path_join(to)) and not DirAccess.dir_exists_absolute(home.path_join(to)):
			found.erase(to)
	return found


static func _size(path: String) -> int:
	return FileAccess.get_size(path) if FileAccess.file_exists(path) else 0


static func _clear(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_clear(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


# Runs something slow without stopping the game.
func _apart(work: Callable) -> Variant:
	var thread := Thread.new()
	thread.start(work)
	while thread.is_alive():
		await get_tree().process_frame
	return thread.wait_to_finish()
