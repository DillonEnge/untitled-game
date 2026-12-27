extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	await _ticks(4)
	var hearts := Simulated.find_all(load("res://combat/heart.gd"))
	var domes := Simulated.find_all(load("res://combat/dome.gd"))
	_check(hearts.size() == 2, "both cyber hearts spawned")
	_check(domes.size() == 2, "both iron domes spawned")
	var commander := await _owner_commander()
	if commander == null or hearts.size() < 2:
		quit(1)
		return
	var soldiers := Simulated.find_all(load("res://units/soldier.gd"))
	Simulated.send_command(commander.possess, [soldiers[0]])
	await _ticks(6)
	Simulated.send_command(commander.fire_bow, [])
	await _ticks(10)
	_check(Simulated.find_all(load("res://combat/missile.gd")).size() >= 1, "bow can launch a missile")
	var director: Node = Simulated.find_all(load("res://battlefield/match_director.gd"))[0]
	var enemy_slot := 1 if int(commander.get("slot")) == 0 else 0
	var enemy_dome: Node3D = null
	for dome: Node3D in Simulated.find_all(load("res://combat/dome.gd")):
		if int(dome.get("slot")) == enemy_slot:
			enemy_dome = dome
	_check(enemy_dome != null, "enemy dome exists")
	if enemy_dome:
		var shot_deadline := Time.get_ticks_msec() + 10000
		while int(enemy_dome.get("intercepts")) == 0 and Time.get_ticks_msec() < shot_deadline:
			await process_frame
		_check(int(enemy_dome.get("intercepts")) == 1, "a bow shot crosses the field to the enemy dome")
		var before_intercepts := int(enemy_dome.get("intercepts"))
		Simulated.send_command(director.debug_spawn_missile, [int(commander.get("slot")), enemy_dome.position + Vector3(0.0, 2.0, 0.0)])
		await _ticks(50)
		_check(int(enemy_dome.get("intercepts")) > before_intercepts, "dome intercepts a qualifying aerial attack")
	var enemy: Node = hearts[1] if int(hearts[0].get("slot")) == int(commander.get("slot")) else hearts[0]
	Simulated.send_command(director.debug_hurt_heart, [enemy, 100])
	var deadline := Time.get_ticks_msec() + 5000
	while int(director.get("winner")) == 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(int(director.get("winner")) != 0, "heart death sets a winner")
	if not failed:
		print("STAGE5 PASS")
	quit(1 if failed else 0)


func _boot() -> bool:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 1:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return false
		await process_frame
	return true


func _owner_commander() -> Node:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		for c: Node in Simulated.find_all(load("res://player/commander.gd")):
			if c.get("is_owner"):
				return c
	_check(false, "a commander was made for the host")
	return null


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
