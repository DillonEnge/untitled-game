extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	_check(current_scene.get_node_or_null("Table") != null, "table mesh is in the scene")
	_check(current_scene.get_node_or_null("Glass") != null, "glass casing is in the scene")
	_check(current_scene.get_node_or_null("TableBody") != null, "table collision body exists")
	_check(current_scene.get_node_or_null("BaseSlot0") != null, "slot 0 base pad exists")
	_check(current_scene.get_node_or_null("BaseSlot1") != null, "slot 1 base pad exists")
	_check(FileAccess.file_exists("res://assets/sculta/table.glb"), "table GLB exported from Sculta")
	_check(FileAccess.file_exists("res://assets/sculta/glass.glb"), "glass GLB exported from Sculta")
	if not failed:
		print("STAGE1 PASS")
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


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
