extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	_check(FileAccess.file_exists("res://addons/purr/plugin.cfg"), "Cheetah plugin stays in place")
	_check(FileAccess.file_exists("res://tools/sculta/sculta"), "Sculta binary stays in place")
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 1:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	var overlay := current_scene.get_node_or_null("DebugOverlay")
	_check(overlay != null, "F3 overlay node exists")
	_check(overlay != null and overlay.get("_on") == false, "overlay starts hidden")
	_key(KEY_F3, true)
	await process_frame
	_key(KEY_F3, false)
	await process_frame
	_check(overlay != null and overlay.get("_on") == true, "F3 toggles the overlay")
	_check(Match.tick >= 1, "match tick is running")
	if not failed:
		print("STAGE0 PASS")
	quit(1 if failed else 0)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
