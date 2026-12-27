extends SceneTree

const PORT := 47123


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 1:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	if not await AuthMe.log_in(AuthMe._value("AUTH_TEST_EMAIL"), AuthMe._value("AUTH_TEST_PASSWORD")):
		printerr("Host login failed: ", AuthMe.last_error)
		quit(1)
		return
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	if not Session.open(PORT):
		quit(1)
		return
	var open_deadline := Time.get_ticks_msec() + 15000
	while not purr.status.get("open", false):
		if Time.get_ticks_msec() >= open_deadline:
			printerr("Host did not open: ", purr.status)
			quit(1)
			return
		await process_frame
	print("HOST_READY")
	var client := OS.create_process(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/client_heads.gd", "--", "--auth"])
	var deadline := Time.get_ticks_msec() + 30000
	var saw_heads := false
	while OS.is_process_running(client) and Time.get_ticks_msec() < deadline:
		saw_heads = saw_heads or Simulated.find_all(load("res://player/head.gd")).size() == 2
		await process_frame
	if OS.is_process_running(client):
		OS.kill(client)
		quit(1)
		return
	var result := OS.get_process_exit_code(client)
	print("host heads: %s client: %d" % [saw_heads, result])
	if saw_heads and result == 0:
		print("HEADS PEER PASS")
		quit(0)
		return
	quit(1)
