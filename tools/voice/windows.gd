extends SceneTree

# Fetches the real programs and models with the game's own code, then has a spoken sentence heard and understood. For a machine
# without them, see .github/workflows/voice.yml.

const CLIP := "res://tools/voice/alpha.wav"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var store := VoiceStore.new()
	var engine := VoiceEngine.new()
	root.add_child(store)
	root.add_child(engine)
	var ok := await store.fetch(true)
	print("fetched %s %s, %s" % [ok, store.error, DirAccess.get_files_at(store.home)])
	if ok:
		engine.start(store.home)
		var until := Time.get_ticks_msec() + 400000
		while not engine.ready_to_hear and engine.error == "" and Time.get_ticks_msec() < until:
			await process_frame
		print("the model answers: %s %s" % [engine.ready_to_hear, engine.error])
		var clip := FileAccess.get_file_as_bytes(CLIP)
		var sound := PackedFloat32Array()
		for i in range(44, clip.size() - 1, 2):
			sound.append(clip.decode_s16(i) / 32768.0)
		var start := Time.get_ticks_msec()
		var said := await engine.hear(sound, clip.decode_u32(24))
		print("heard in %d ms: %s %s" % [Time.get_ticks_msec() - start, said, engine.error])
		start = Time.get_ticks_msec()
		var answer := await engine.think(VoiceEngine.SCENE, "root ::= \"- Alpha: \" (\"move to \" (\"our base\" | \"middle crossing\") | \"hold\") \"\\nsay: \" [A-Za-z ,.]{1,40}", said)
		print("understood in %d ms: %s" % [Time.get_ticks_msec() - start, answer])
		ok = "lpha" in said and answer.begins_with("- Alpha: move to middle crossing")
		engine.stop()
		var left := []
		if OS.get_name() == "Windows":
			# It has 3 GB to give back first.
			for i in 20:
				left.clear()
				OS.execute("tasklist", ["/FI", "IMAGENAME eq llama-server.exe"], left)
				if not "llama-server" in str(left):
					break
				await create_timer(0.5).timeout
			ok = ok and not "llama-server" in str(left)
		print("nothing runs on after it: %s" % [left])
	print("WINDOWS VOICE ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
