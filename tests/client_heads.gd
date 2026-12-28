extends "res://tests/harness.gd"

const PORT := 47123


func _run() -> void:
	if not await _boot():
		return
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
