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
	if not await AuthMe.log_in(AuthMe._value("AUTH_TEST_EMAIL_2"), AuthMe._value("AUTH_TEST_PASSWORD_2")):
		printerr("Client login failed: ", AuthMe.last_error)
		quit(1)
		return
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	var port := OS.get_environment("AUTH_TEST_PORT")
	if port == "":
		port = str(PORT)
	if not Session.join("127.0.0.1:%s" % port):
		quit(1)
		return
	var deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if purr.status.get("state", 0) != 2 or purr.status.get("server", true):
			continue
		if Simulated.find_all(load("res://player/head.gd")).size() == 2:
			print("client saw both heads")
			quit(0)
			return
	printerr("client didn't see both heads: ", purr.status)
	quit(1)
