extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	var startup_deadline := Time.get_ticks_msec() + 30000
	while current_scene == null or Match.tick < 20:
		if Time.get_ticks_msec() >= startup_deadline:
			printerr("Timed out waiting for the main scene and the first match tick")
			quit(1)
			return
		await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	var prefs := root.get_node("Prefs")
	# Not the player's own settings file.
	prefs.path = "user://test_prefs.cfg"
	prefs.reset()
	var menu := current_scene.get_node("Menu")
	var rig := current_scene.get_node("MacroRig")
	_check(menu.get("_settings") != null, "settings can be opened")
	(menu.get("_settings") as Button).pressed.emit()
	await process_frame
	_check(bool(menu.get("settings_open")), "settings opens")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(560, 300)]:
		root.size = size
		for i in 4:
			await process_frame
		var sheet := (menu.get("_sheet") as Control).get_global_rect()
		_check(root.get_visible_rect().encloses(sheet), "the settings panel and its Close button fit in %s" % size)
		_check(root.get_visible_rect().encloses((menu.get("_lobby") as Control).get_global_rect()), "the top bar fits in %s" % size)
	root.size = Vector2i(1280, 720)
	await process_frame
	var yaw: float = rig.get("_yaw")
	rig.call("look", Vector2(40, 0))
	_check(is_equal_approx(float(rig.get("_yaw")), yaw), "look stays still while settings are open")
	prefs.look = 2.0
	(menu.get("_settings") as Button).pressed.emit()
	await process_frame
	_check(not bool(menu.get("settings_open")), "settings closes")
	yaw = float(rig.get("_yaw"))
	rig.call("look", Vector2(40, 0))
	_check(is_equal_approx(float(rig.get("_yaw")), yaw - 40.0 * 0.005 * 2.0), "look speed scales the turn")
	prefs.labels = false
	await process_frame
	await process_frame
	_check(not _any_tag_visible(), "board labels can be hidden")
	prefs.hints = false
	await process_frame
	_check(not (menu.get("_help") as Label).visible, "control hints can be hidden")
	prefs.reset()
	await process_frame
	_check(prefs.look == 1.0 and prefs.labels and prefs.hints, "reset restores the defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))
	if not failed:
		print("SETTINGS PASS")
	quit(1 if failed else 0)


func _any_tag_visible() -> bool:
	return _tag_visible(current_scene)


func _tag_visible(node: Node) -> bool:
	if node is Label3D and (node as Label3D).visible and (node as Label3D).text != "":
		return true
	for child in node.get_children():
		if _tag_visible(child):
			return true
	return false


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	failed = failed or not ok
