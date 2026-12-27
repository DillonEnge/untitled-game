extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	_check(not AuthFlag.on(), "auth stays off without --auth")
	_check(str(ProjectSettings.get_setting("cheetah/authenticator", "")) == "", "default run names no authenticator")
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 1:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	var menu := current_scene.get_node_or_null("Menu")
	_check(menu != null, "menu exists")
	_check(menu != null and menu.get("_email") == null, "login fields stay hidden")
	_check(menu != null and menu.get("_host") != null and not menu.get("_host").disabled, "Host is open without login")
	_check(menu != null and menu.get("_join") != null and not menu.get("_join").disabled, "Join is open without login")
	if not failed:
		print("AUTH OFF PASS")
	quit(1 if failed else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
