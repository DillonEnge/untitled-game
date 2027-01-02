class_name VoiceEngine
extends Node

# Runs the two programs: one writes down what was said, the other turns that into orders. Both are apart from the game, so neither
# can take it down. The second one answers on this machine only, and only to whoever knows the key made up for this run.

const SYSTEM := """You are the radio officer in a table war game. Turn what the commander says into orders, one to a line. Speech recognition wrote the text, so words can be misheard: take the closest sensible meaning.
"- who: order" starts at once. "then who: order" waits until the line before it is done, whoever did that.
If the commander names the steps, give just those. If the commander gives a goal, give the steps that reach it with what is at hand, and leave out what is already done. Bridges, crews and supplies that are missing are added by the game, so do not add them.
Who: a unit by its name, "selected" for what the commander has selected, "all soldiers", "all workers", or "any worker", "any soldier", "any humvee" when no unit is named and one is enough. "them" without a name is selected, or else who was ordered last.
Orders: move to, cross at (to the other bank), attack (people), blow up (a building or vehicle, with a charge), hold, get in, get out, run forge, form squad, mine, boil (a pond, which makes clouds that hide), build a bridge, launcher, pipe or trench at, haul from (a humvee fetches metal), supply launcher (a humvee brings arms), aim at, fire one, fire all, clear sky over (the launcher opens the clouds), deploy, cancel. The base can train, plan, rally at, cancel.
"here", "there" and "this" are the spot the commander points at: write here.
If nothing is ordered, give no order lines. End with "say: " and what the units answer, in a few words."""
# Once it is trained on this game, this is all it needs to be told.
const TAUGHT := "You are the radio officer in a table war game. Turn what the commander says into orders, one to a line."
const SCENE := """Stock: 9 metal, 4 oil, 12 arms.
Alpha: 4 soldiers, holding at our base.
Bravo: 3 soldiers, holding at middle crossing.
soldier one: holding at our base, no charge.
worker one: at the forge at our base.
worker two: mining at our near metal.
humvee one: empty at our base.
launcher: crewed, 4 rockets, no aim at our base.
Bridges: near none, middle built, far none.
Seen: enemy squad of 3 at their near river metal, enemy humvee at their base.
Last ordered: Bravo."""
const TURNS := [
	["bravo dig in right there and dont move", "- any worker: build trench at here\n- Bravo: move to here\nthen Bravo: hold\nsay: Bravo digging in."],
	["what a mess", "say: Standing by, commander."],
	["get alpha to the other side up at the far end", "- Alpha: cross at far crossing\nsay: Bridge first, then Alpha crosses."],
	["rocket their heart one to start with then the rest", "- launcher: aim at enemy heart\nthen launcher: fire one\nthen launcher: fire all\nsay: Launcher aiming at their heart."],
	["couple of soldiers and a humvee", "- base: train 2 soldier\n- base: train 1 humvee\nsay: Forge is on it."],
	["drive alpha over to their near metal by the river and clear out that squad", "- Alpha: get in any humvee\nthen Alpha: move to their near river metal\nthen Alpha: get out\nthen Alpha: attack enemy squad\nsay: Alpha mounting up."],
	["i cant see a thing at the middle crossing", "- launcher: clear sky over middle crossing\nsay: Opening the sky."],
	["smoke the place up and when its thick bravo goes for their forge", "- any worker: boil our near pond\nthen Bravo: blow up enemy forge\nsay: Boiling now. Bravo waits for the cloud."],
	["were broke get some metal in", "- any worker: mine our near metal\n- any humvee: haul from our near metal\nsay: Metal is coming."],
	["fetch them back", "- Bravo: move to our base\nsay: Bravo coming home."],
	["belay that alpha", "- Alpha: cancel\nsay: Alpha stands down."],
]

var folder := ""
# True once the model answers.
var ready_to_hear := false
var error := ""
var _pid := -1
var _port := 0
var _key := ""
var _wait := 0.0
var _asked := false


func start(from: String) -> void:
	stop()
	folder = from
	error = ""
	# A port nobody has.
	var probe := TCPServer.new()
	probe.listen(0, "127.0.0.1")
	_port = probe.get_local_port()
	probe.stop()
	_key = Crypto.new().generate_random_bytes(24).hex_encode()
	# Not on the command line, where every program can read it.
	OS.set_environment("LLAMA_API_KEY", _key)
	var args := ["-m", folder.path_join("mind.gguf"), "--host", "127.0.0.1", "--port", str(_port), "-c", "6144", "-np", "1", "--jinja", "--no-webui", "--log-disable", "--sleep-idle-seconds", "600"]
	if FileAccess.file_exists(folder.path_join("game.gguf")):
		args.append_array(["--lora", folder.path_join("game.gguf")])
	_pid = OS.create_process(_program("mind", "llama-server"), args)
	OS.unset_environment("LLAMA_API_KEY")
	if _pid <= 0:
		error = "The voice program does not start."


func _program(dir: String, name: String) -> String:
	return folder.path_join(dir).path_join(name + (".exe" if OS.get_name() == "Windows" else ""))


func running() -> bool:
	return _pid > 0


func stop() -> void:
	ready_to_hear = false
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	_wait -= delta
	if _pid <= 0 or ready_to_hear or _asked or _wait > 0.0:
		return
	_wait = 0.5
	if not OS.is_process_running(_pid):
		_pid = -1
		error = "The voice program stopped. Is there enough memory?"
		return
	_asked = true
	var health := await _post("/health", "", HTTPClient.METHOD_GET)
	if not health.is_empty():
		# The first answer reads the long part that never changes. After it that part is kept. On a processor alone that takes a minute.
		await think("Seen: nobody.", 'root ::= "say: " [a-z]{1,4}', "hello", 300.0)
		ready_to_hear = _pid > 0
	_asked = false


func open_microphone(on: bool) -> bool:
	return AudioServer.set_input_device_active(on) == OK or not on


# What was said, or "". The recording is on the disk only while it is read.
func hear(samples: PackedFloat32Array, rate: int) -> String:
	var path := folder.path_join("said-%d.wav" % OS.get_process_id())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		error = "The voice folder cannot be written to."
		return ""
	file.store_buffer(wav(samples, rate))
	file.close()
	var out := []
	var words := folder.path_join("words")
	var args := ["--num-threads=4", "--moonshine-encoder=" + words.path_join("encoder_model.ort"), "--moonshine-merged-decoder=" + words.path_join("decoder_model_merged.ort"), "--tokens=" + words.path_join("tokens.txt"), path]
	var thread := Thread.new()
	thread.start(func() -> int: return OS.execute(_program("ears", "sherpa-onnx-offline"), args, out, true))
	while thread.is_alive():
		await get_tree().process_frame
	var code: int = thread.wait_to_finish()
	DirAccess.remove_absolute(path)
	if code != 0 or out.is_empty():
		error = "The speech program failed."
		return ""
	for line: String in str(out[0]).split("\n"):
		if line.begins_with("{"):
			var found: Variant = JSON.parse_string(line)
			if found is Dictionary:
				return str(found.get("text", "")).strip_edges()
	return ""


# 16 bits, one channel.
static func wav(samples: PackedFloat32Array, rate: int) -> PackedByteArray:
	var head := StreamPeerBuffer.new()
	head.put_data("RIFF".to_ascii_buffer())
	head.put_u32(36 + samples.size() * 2)
	head.put_data("WAVEfmt ".to_ascii_buffer())
	head.put_u32(16)
	head.put_u16(1)
	head.put_u16(1)
	head.put_u32(rate)
	head.put_u32(rate * 2)
	head.put_u16(2)
	head.put_u16(16)
	head.put_data("data".to_ascii_buffer())
	head.put_u32(samples.size() * 2)
	for one in samples:
		head.put_16(int(clampf(one, -1.0, 1.0) * 32767.0))
	return head.data_array


# The same for every question but the last message, so the program can keep what it read.
static func messages(scene: String, said: String, taught: bool) -> Array:
	var out := [{"role": "system", "content": TAUGHT if taught else SYSTEM}]
	for turn: Array in [] if taught else TURNS:
		out.append({"role": "user", "content": SCENE + "\n\nCommander: " + turn[0]})
		out.append({"role": "assistant", "content": turn[1]})
	out.append({"role": "user", "content": scene + "\n\nCommander: " + said})
	return out


# The order lines for what was said, or "".
func think(scene: String, grammar: String, said: String, limit := 30.0) -> String:
	var ask := {"messages": messages(scene, said, FileAccess.file_exists(folder.path_join("game.gguf"))), "temperature": 0, "max_tokens": 200, "cache_prompt": true, "chat_template_kwargs": {"enable_thinking": false}, "grammar": grammar}
	var answer := await _post("/v1/chat/completions", JSON.stringify(ask), HTTPClient.METHOD_POST, limit)
	var choices: Array = answer.get("choices", [])
	return "" if choices.is_empty() else str(choices[0].message.content)


func _post(where: String, body: String, method := HTTPClient.METHOD_POST, limit := 30.0) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = limit
	add_child(http)
	var headers := ["Content-Type: application/json", "Authorization: Bearer " + _key]
	if http.request("http://127.0.0.1:%d%s" % [_port, where], headers, method, body) != OK:
		http.queue_free()
		return {}
	var answer: Array = await http.request_completed
	http.queue_free()
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		return {}
	var found: Variant = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8())
	return found if found is Dictionary else {}
