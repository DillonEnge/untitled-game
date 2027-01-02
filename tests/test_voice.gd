extends "res://tests/harness.gd"

# Spoken orders without the programs: who may fetch them, what the table is in words, what an answer makes the units do, and the
# giant at its microphone.

var _server := TCPServer.new()
var _file := PackedByteArray()
var _asked := PackedStringArray()


# Answers what the test tells it to.
class Dummy extends VoiceEngine:
	var says := ""
	var grammar := ""

	func start(_from: String) -> void:
		_pid = 1
		ready_to_hear = true

	func stop() -> void:
		_pid = -1

	func _process(_delta: float) -> void:
		pass

	func open_microphone(_on: bool) -> bool:
		return true

	func hear(_samples: PackedFloat32Array, _rate: int) -> String:
		return "alpha go there"

	func think(_scene: String, allowed: String, _said: String, _limit := 30.0) -> String:
		grammar = allowed
		return says


func _run() -> void:
	if not await _boot():
		return
	var voice := current_scene.get_node("Voice") as Voice
	var dummy := Dummy.new()
	voice.engine.free()
	voice.engine = dummy
	voice.add_child(dummy)
	root.get_node("Prefs").voice = true
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_store, [me.slot, 30, 20])
	var a := _own_soldier()
	var b := _own_soldier(a)
	await _teleport(a, Vector3(20.0 * side, 0.05, 0.0))
	await _teleport(b, Vector3(20.0 * side, 0.05, 4.0))
	for one: Soldier in [a, b]:
		Simulated.send_command(me.send_squad, [one, 3])
	await _ticks(20)
	var scene := voice.scene
	_check(scene.who.has("Alpha") and scene.who["Alpha"].size() == 2, "the first squad is Alpha: %s" % [scene.who.keys()])
	_check(str(a.get_meta("call")) == "Alpha", "and its mark says so")
	var text := scene.text()
	_check("Alpha: 2 soldiers, holding at " in text and "Bridges: near none, middle none, far none" in text, "the table in words:\n%s" % text)
	_check(scene.places["near crossing"].z * (1.0 if me.slot == 0 else -1.0) < 0.0, "near is on the side of the player")
	var grammar := scene.grammar()
	_check("\"Alpha\"" in grammar and not "supply launcher" in grammar and not "Bravo" in grammar, "only what is there can be answered")

	# An idea: nobody said that a bridge has to be built first.
	dummy.says = "- Alpha: cross at middle crossing\nthen Alpha: hold\nsay: On our way."
	await voice.obey("get alpha across in the middle", [])
	var plan := voice.plan
	_check(plan.steps.map(func(step: VoicePlan.Step) -> String: return step.what) == ["build bridge", "cross at", "hold"], "the game adds the bridge: %s" % [plan.steps.map(func(step: VoicePlan.Step) -> String: return step.line())])
	await _until(func() -> bool: return not Simulated.find_all(Bridge).is_empty(), 3.0)
	_check(Simulated.find_all(Bridge).size() == 1 and a.duty == Soldier.Duty.HOLD, "it is planned, and Alpha waits for it")
	_check(Simulated.find_all(Worker).any(func(hand: Worker) -> bool: return hand.team_slot == me.slot and hand.task == "B"), "a worker goes to build it")
	Simulated.send_command(director.debug_break_bridges, [])
	Simulated.send_command(director.debug_plant_bridge, [me.slot])
	await _until(func() -> bool: return a.duty == Soldier.Duty.MOVE, 4.0)
	_check(a.duty == Soldier.Duty.MOVE, "with the bridge there Alpha goes")
	await _until(func() -> bool: return plan.steps.is_empty(), 30.0)
	_check(plan.steps.is_empty() and Rules.bank(a.position) * side < 0.0 and Rules.bank(b.position) * side < 0.0, "and is on the other bank: %s %s" % [a.position, b.position])

	# The hand takes a unit out of its chain.
	dummy.says = "- Alpha: move to our base\nthen Alpha: move to their base\nsay: Going."
	await voice.obey("home and back", [])
	_check(plan.steps.size() == 2, "two steps")
	orders.by_hand.emit([a])
	_check(plan.steps.size() == 2 and plan.steps[0].units == [b], "one of them gets an order by hand and leaves")
	orders.by_hand.emit([b])
	_check(plan.steps.is_empty(), "with the last one the chain ends")
	dummy.says = "- any worker: boil our near pond\nthen Alpha: hold\nsay: Yes."
	Simulated.send_command(director.debug_store, [me.slot, 30, -1000])
	await _ticks(10)
	director = Simulated.find_all(MatchDirector)[0]
	if int(director.oil_bank.get(me.slot, 0)) <= 0:
		await voice.obey("make a cloud", [])
		_check(not plan.steps.any(func(step: VoicePlan.Step) -> bool: return step.what == "boil"), "without oil nobody boils")
	plan.clear()
	var before := str(director.forge_queue.get(me.slot, "")).length()
	dummy.says = "- base: train 2 soldier\n- base: fly to the moon\nnonsense\nsay: Yes."
	await voice.obey("two soldiers", [])
	await _until(func() -> bool: return str(director.forge_queue.get(me.slot, "")).length() >= before + 2, 2.0)
	_check(str(director.forge_queue.get(me.slot, "")).count("S") >= 2, "the forge gets two soldiers, and nonsense does nothing")

	# Here is where the pointer was at that word.
	var points := [[0.1, Vector3.LEFT], [1.0, Vector3.UP], [1.9, Vector3.RIGHT]]
	_check(Voice.spots("there goes one and then here", points) == [Vector3.UP, Vector3.RIGHT], "each here is a spot of its own: %s" % [Voice.spots("there goes one and then here", points)])

	# The key and the microphone of the giant.
	var head: FocusHead = Simulated.find_all(FocusHead).filter(func(one: FocusHead) -> bool: return one.slot == me.slot)[0]
	var ring := head.get_node("Body/Mic").find_child("tally", true, false) as MeshInstance3D
	var paint := ring.material_override as StandardMaterial3D
	await _until(func() -> bool: return head.speak_left <= 0.0 and paint.emission_energy_multiplier < 0.01, 4.0)
	_point_at(Vector3(30.0 * side, 0.0, 10.0))
	dummy.says = "- Alpha: move to here\nsay: Moving."
	_key(Voice.KEY, true)
	await _ticks(240)
	_check(voice.holding and me.talks and paint.emission_energy_multiplier > 1.0, "the microphone stays lit for as long as the key is down")
	_key(Voice.KEY, false)
	var close := func() -> bool: return a.duty == Soldier.Duty.MOVE and Vector2(a.goal.x - 30.0 * side, a.goal.z - 10.0).length() < 6.0
	await _until(close, 3.0)
	_check(close.call(), "Alpha goes where the player pointed: %s" % a.goal)
	await _until(func() -> bool: return paint.emission_energy_multiplier < 0.01, 3.0)
	_check(not me.talks and paint.emission_energy_multiplier < 0.01, "and it goes dark after")
	root.get_node("Prefs").voice = false
	await _downloads()
	_finish("VOICE")


func _downloads() -> void:
	var desktop := ["windows", "template", "pc"]
	var on := func(tags: Array) -> bool: return VoiceStore.allowed(func(tag: String) -> bool: return tag in tags)
	_check(on.call(desktop), "a Windows desktop may fetch the models")
	for tags: Array in [["web", "template"], ["web", "web_windows", "windows", "template"], ["mobile", "android", "template"], ["mobile", "windows", "template"], ["linux", "template", "pc"], ["windows", "editor", "pc"]]:
		_check(not on.call(tags), "nothing is fetched on %s" % [tags])
	var store := VoiceStore.new()
	root.add_child(store)
	store.home = OS.get_user_data_dir().path_join("voice_test")
	store.files = []
	_check(not await store.fetch(false) and _asked.is_empty() and not DirAccess.dir_exists_absolute(store.home), "a refused download touches nothing: %s" % store.error)
	_server.listen(0, "127.0.0.1")
	process_frame.connect(_serve)
	for i in VoiceStore.PIECE / 1024 + 300:
		_file.append_array(PackedByteArray([i % 251, 7, 9, i % 13]))
	_file.resize(VoiceStore.PIECE + 1000)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(_file)
	store.files = [{"url": "http://127.0.0.1:%d/a" % _server.get_local_port(), "size": _file.size(), "sha256": hash.finish().hex_encode(), "to": "a.gguf", "strip": -1}]
	var halt := func(done: int, _total: int) -> void:
		if done == VoiceStore.PIECE:
			store.stop()
	store.progress.connect(halt)
	_check(not await store.fetch(true) and "goes on" in store.error, "it can be stopped: %s" % store.error)
	store.progress.disconnect(halt)
	_check(await store.fetch(true) and _asked.size() == 2 and "bytes=%d-" % VoiceStore.PIECE in _asked[1], "and goes on where it was: %s" % store.error)
	_check(FileAccess.get_file_as_bytes(store.home.path_join("a.gguf")) == _file, "the file is whole")
	DirAccess.remove_absolute(store.home.path_join("a.gguf"))
	DirAccess.remove_absolute(store.home.path_join("voice.json"))
	store._have = {}
	_file[5] = 1
	_check(not await store.fetch(true) and "damaged" in store.error and not FileAccess.file_exists(store.home.path_join("a.gguf")), "a damaged one is thrown away: %s" % store.error)
	process_frame.disconnect(_serve)
	DirAccess.remove_absolute(store.home)
	store.queue_free()


# One request at a time, with ranges.
func _serve() -> void:
	if not _server.is_connection_available():
		return
	var peer := _server.take_connection()
	var ask := ""
	var until := Time.get_ticks_msec() + 2000
	while not "\r\n\r\n" in ask and Time.get_ticks_msec() < until:
		peer.poll()
		if peer.get_available_bytes() > 0:
			ask += peer.get_utf8_string(peer.get_available_bytes())
	_asked.append(ask)
	var range := ask.get_slice("bytes=", 1).get_slice("\r\n", 0).split("-")
	var body := _file.slice(int(range[0]), int(range[1]) + 1)
	peer.put_data(("HTTP/1.1 206 Partial Content\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()).to_ascii_buffer())
	# HTTPRequest reads on its own thread.
	peer.put_data(body)
