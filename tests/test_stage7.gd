extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	await _ticks(4)
	_check(current_scene.find_child("LumberPile", true, false) == null, "lumber oil stays gated")
	_check(current_scene.find_child("LakeIntake", true, false) == null, "lake plumbing stays gated")
	_check(not FileAccess.file_exists("res://economy/lumber.gd"), "no lumber economy script")
	_check(not FileAccess.file_exists("res://economy/lake.gd"), "no lake plumbing script")
	if not failed:
		print("STAGE7 PASS")
	quit(1 if failed else 0)


func _ticks(count: int) -> void:
	var until := Match.tick + count
	var deadline := Time.get_ticks_msec() + 10000
	while Match.tick < until and Time.get_ticks_msec() < deadline:
		await process_frame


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
