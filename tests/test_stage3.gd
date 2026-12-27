extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	var commander := await _owner_commander()
	if commander == null:
		quit(1)
		return
	var soldiers: Array = []
	var deadline := Time.get_ticks_msec() + 10000
	while soldiers.size() < 2 and Time.get_ticks_msec() < deadline:
		await process_frame
		soldiers = Simulated.find_all(load("res://units/soldier.gd"))
	_check(soldiers.size() >= 2, "starting soldiers spawned")
	if soldiers.size() < 2:
		quit(1)
		return
	var first: Node = soldiers[0]
	var second: Node = soldiers[1]
	Simulated.send_command(commander.possess, [first])
	await _ticks(8)
	_check(commander.mode == Commander.Mode.POSSESSING, "possess starts the flight into the soldier")
	_check(_glows(first), "possessed soldier glows")
	await _land(commander)
	_check(commander.mode == Commander.Mode.POSSESSED, "possess enters soldier view")
	Simulated.send_command(commander.hop, [second])
	await _ticks(8)
	_check(_glows(second), "hop moves the glow")
	_check(not _glows(first), "previous soldier loses glow")
	await _land(commander)
	var director: Node = Simulated.find_all(load("res://battlefield/match_director.gd"))[0]
	Simulated.send_command(director.debug_kill, [second])
	await _ticks(8)
	_check(commander.mode == Commander.Mode.SPECTATING, "death starts spectator lockout")
	_check(float(commander.get("spectator_left")) > 0.0, "spectator timer is running")
	if not failed:
		print("STAGE3 PASS")
	quit(1 if failed else 0)


func _glows(soldier: Node) -> bool:
	return (soldier.get_node("Glow") as Node3D).visible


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


func _land(commander: Commander) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while commander.mode == Commander.Mode.POSSESSING and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
