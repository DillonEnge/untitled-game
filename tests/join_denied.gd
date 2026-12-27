extends SceneTree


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
	var denied := false
	var message := ""
	Session.disconnected.connect(func(reason: Session.Reason, text: String) -> void:
		if reason == Session.Reason.DENIED:
			denied = true
			message = text
	)
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	var port := OS.get_environment("AUTH_TEST_PORT")
	if port == "":
		port = "47123"
	if not Session.join("127.0.0.1:%s" % port):
		quit(1)
		return
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if int(purr.status.get("reason", -1)) == Session.Reason.DENIED:
			denied = true
			message = str(purr.status.get("message", message))
		if denied:
			print("join denied: ", message)
			quit(0)
			return
		if purr.status.get("state", 0) == 2 and not purr.status.get("server", true):
			printerr("unauthenticated join was accepted")
			quit(1)
			return
	printerr("unauthenticated join was not denied: ", purr.status)
	quit(1)
