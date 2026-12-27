extends SceneTree


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or Match.tick < 1:
		await process_frame
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	Session.join("127.0.0.1:47125")
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if purr.status.get("state", 0) != 2 or purr.status.get("server", true):
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if not commander.is_owner:
				continue
			for i in 30:
				await process_frame
			# A guest must not reach the debug commands.
			var director: MatchDirector = Simulated.find_all(MatchDirector)[0]
			Simulated.send_command(director.debug_set_weather, [2])
			var until := Time.get_ticks_msec() + 1000
			while Time.get_ticks_msec() < until:
				await process_frame
			var cam := root.get_camera_3d()
			var left := cam.unproject_position(commander.base_position()).x < cam.unproject_position(-commander.base_position()).x
			print("client slot %d own base left %s" % [commander.slot, left])
			quit(0 if commander.slot == 1 and left else 1)
			return
	quit(1)
