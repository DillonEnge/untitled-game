extends SceneTree

# A guest joins, leaves and another takes the same side.


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or Match.tick < 1:
		await process_frame
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	Session.open(47125)
	var ok := true
	for guest in 2:
		var client := OS.create_process(OS.get_executable_path(), ["--headless", "--path",
			ProjectSettings.globalize_path("res://"), "--script", "res://tests/client_leave.gd"])
		var deadline := Time.get_ticks_msec() + 30000
		var most := 0
		while OS.is_process_running(client) and Time.get_ticks_msec() < deadline:
			most = maxi(most, Simulated.find_all(Commander).size())
			await process_frame
		if OS.is_process_running(client):
			OS.kill(client)
		var result := OS.get_process_exit_code(client)
		deadline = Time.get_ticks_msec() + 10000
		while Simulated.find_all(Commander).size() > 1 and Time.get_ticks_msec() < deadline:
			await process_frame
		var left := Simulated.find_all(Commander).size()
		var soldiers := Simulated.find_all(Soldier).size()
		var weather: int = Simulated.find_all(Rules)[0].weather
		print("guest %d: exit %d, commanders %d then %d, soldiers %d, weather %d" % [guest, result, most, left, soldiers, weather])
		ok = ok and result == 0 and most == 2 and left == 1 and soldiers == 4 and weather != 2
	print("LEAVE PASS" if ok else "LEAVE FAIL")
	quit(0 if ok else 1)
