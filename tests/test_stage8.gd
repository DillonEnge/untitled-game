extends "res://tests/harness.gd"

const PORT := 47124


func _run() -> void:
	_check(AuthFlag.on(), "stage 8 runs with --auth")
	_check(str(ProjectSettings.get_setting("cheetah/authenticator", "")) == "res://auth_me_authenticator.gd", "auth-me is the match authenticator")
	_check(int(ProjectSettings.get_setting("cheetah/hosting_mode", 1)) == 0, "hosting mode is player hosted")
	_check(FileAccess.file_exists("res://auth_me.gd"), "auth-me client exists")
	if not await _boot():
		return
	var email := AuthMe._value("AUTH_TEST_EMAIL")
	var password := AuthMe._value("AUTH_TEST_PASSWORD")
	var email2 := AuthMe._value("AUTH_TEST_EMAIL_2")
	var password2 := AuthMe._value("AUTH_TEST_PASSWORD_2")
	_check(email != "" and password != "" and email2 != "" and password2 != "", "auth-me test accounts are set")
	_check(AuthMe.api_key() != "", "AUTH_API_KEY is set")
	if failed:
		quit(1)
		return
	AuthMe.clear()
	_check(not AuthMe.logged_in(), "session starts logged out")
	var logged := await AuthMe.log_in(email, password)
	_check(logged, "auth-me login works")
	_check(await AuthMe.validate(AuthMe.email, AuthMe.token), "auth-me accepts the login token")
	_check(not await AuthMe.validate(AuthMe.email, "not-a-token"), "auth-me rejects a bad token")
	if failed:
		quit(1)
		return
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	if not Session.open(PORT):
		_check(false, "authenticated host opens a room")
		quit(1)
		return
	var open_deadline := Time.get_ticks_msec() + 15000
	while not purr.status.get("open", false):
		if Time.get_ticks_msec() >= open_deadline:
			_check(false, "authenticated host opens a room")
			printerr("Host did not open: ", purr.status)
			quit(1)
			return
		await process_frame
	_check(true, "authenticated host opens a room")
	OS.set_environment("AUTH_TEST_PORT", str(PORT))
	var denied := OS.create_process(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/join_denied.gd", "--", "--auth"])
	var deny_deadline := Time.get_ticks_msec() + 20000
	while OS.is_process_running(denied) and Time.get_ticks_msec() < deny_deadline:
		await process_frame
	if OS.is_process_running(denied):
		OS.kill(denied)
		_check(false, "unauthenticated join is denied")
	else:
		_check(OS.get_process_exit_code(denied) == 0, "unauthenticated join is denied")
	var client := OS.create_process(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/client_heads.gd", "--", "--auth"])
	var join_deadline := Time.get_ticks_msec() + 30000
	var saw_heads := false
	while OS.is_process_running(client) and Time.get_ticks_msec() < join_deadline:
		saw_heads = saw_heads or Simulated.find_all(FocusHead).size() == 2
		await process_frame
	if OS.is_process_running(client):
		OS.kill(client)
		_check(false, "authenticated join enters the match")
	else:
		_check(OS.get_process_exit_code(client) == 0 and saw_heads, "authenticated join enters the match")
	_finish("STAGE8")
