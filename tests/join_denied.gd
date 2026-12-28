extends "res://tests/harness.gd"

# Members, not locals: a lambda gets its own copy of a local.
var denied := false
var message := ""


func _run() -> void:
	if not await _boot():
		return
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
