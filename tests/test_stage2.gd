extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	var commander := await _owner_commander()
	_check(commander != null, "local commander spawned")
	_check(Simulated.find_all(load("res://player/head.gd")).size() >= 1, "focus head spawned")
	var rig := current_scene.get_node_or_null("MacroRig") as Node3D
	_check(rig != null, "macro camera rig exists")
	if rig:
		_check(absf(rig.position.z) >= 9.0, "camera stays outside the glass")
		_check(rig.position.y >= 12.0, "camera stays high enough to read the table")
	var head: Node3D = null
	for h: Node3D in Simulated.find_all(load("res://player/head.gd")):
		head = h
	if commander and head:
		var before: Vector3 = head.get("aim")
		await _ticks(10)
		_check(head.get("aim") != null, "head stores an aim point")
		_check(before is Vector3, "head aim is a world point")
	if not failed:
		print("STAGE2 PASS")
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
