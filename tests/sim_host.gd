extends "res://tests/harness.gd"

# Opens a local two-peer match and plays slot 0 until a heart falls or the run fails.
# Do not pass --fixed-fps. On this two-peer match it freezes the guest input.

const PORT := 47127


func _run() -> void:
	if not await _boot():
		return
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	if not Session.open(PORT):
		printerr("Host did not open")
		quit(1)
		return
	var opened := Time.get_ticks_msec() + 15000
	while not purr.status.get("open", false):
		if Time.get_ticks_msec() >= opened:
			printerr("Host did not open: ", purr.status)
			quit(1)
			return
		await process_frame
	var client := OS.create_process(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://tests/sim_client.gd"])
	var joined := Time.get_ticks_msec() + 30000
	while Simulated.find_all(Commander).size() < 2:
		if Time.get_ticks_msec() >= joined or not OS.is_process_running(client):
			printerr("Guest did not join")
			if OS.is_process_running(client):
				OS.kill(client)
			quit(1)
			return
		await process_frame
	print("SIM JOIN commanders %d soldiers %d" % [Simulated.find_all(Commander).size(), Simulated.find_all(Soldier).size()])
	var bot: RefCounted = load("res://tests/sim_bot.gd").new()
	bot.set("tree", self)
	bot.set("host", true)
	var wall0 := Time.get_ticks_msec()
	await bot.run()
	var wall := (Time.get_ticks_msec() - wall0) / 1000.0
	var client_code := 0
	if OS.is_process_running(client):
		var until := Time.get_ticks_msec() + 30000
		while OS.is_process_running(client) and Time.get_ticks_msec() < until:
			await process_frame
		if OS.is_process_running(client):
			OS.kill(client)
			bot.fails.append("client still running after match")
	else:
		client_code = OS.get_process_exit_code(client)
		if client_code != 0:
			bot.fails.append("client exit %d" % client_code)
	bot.report(wall, client_code)
	quit(0 if bot.passed() else 1)
