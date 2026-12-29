extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	var prefs := root.get_node("Prefs")
	# Not the player's own settings file.
	prefs.path = "user://test_prefs.cfg"
	prefs.reset()
	var menu := current_scene.get_node("Menu")
	var rig := current_scene.get_node("MacroRig")
	_check((current_scene.get_node("Hud")._menu_button as Button).is_visible_in_tree(), "the Menu button is on screen")
	menu.toggle()
	await process_frame
	_check(bool(menu.get("settings_open")), "settings opens")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(560, 300)]:
		root.size = size
		for i in 4:
			await process_frame
		var sheet := (menu.get("_sheet") as Control).get_global_rect()
		_check(root.get_visible_rect().encloses(sheet), "the settings panel and its Close button fit in %s" % size)
		_check(root.get_visible_rect().encloses((current_scene.get_node("Hud")._top as Control).get_global_rect()), "the top bar fits in %s" % size)
	root.size = Vector2i(1280, 720)
	await process_frame
	var yaw: float = rig.get("_yaw")
	rig.call("look", Vector2(40, 0))
	_check(is_equal_approx(float(rig.get("_yaw")), yaw), "look stays still while settings are open")
	prefs.look = 2.0
	menu.toggle()
	await process_frame
	_check(not bool(menu.get("settings_open")), "settings closes")
	yaw = float(rig.get("_yaw"))
	rig.call("look", Vector2(40, 0))
	_check(is_equal_approx(float(rig.get("_yaw")), yaw - 40.0 * 0.005 * 2.0), "look speed scales the turn")
	var marks := current_scene.get_node("MarkLayer/Marks")
	_check(not marks.shown.is_empty(), "names are on the board")
	prefs.labels = false
	await process_frame
	await process_frame
	_check(marks.shown.is_empty(), "names on the board can be hidden")
	prefs.hints = false
	await process_frame
	_check(not (current_scene.get_node("Hud")._help as Label).visible, "control hints can be hidden")
	menu._next_clouds()
	_check(prefs.clouds == 1 and "medium" in (menu._clouds as Button).text, "cloud detail can be lowered")
	for i in 3:
		menu._next_clouds()
	await process_frame
	_check("medium" in (menu._clouds as Button).text and current_scene.get_node("AirView").visible, "no detail turns the clouds off")
	var light := current_scene.get_node("DirectionalLight3D") as DirectionalLight3D
	_check(light.shadow_enabled, "lower cloud detail keeps the shadows")
	prefs.shadows = false
	await process_frame
	await process_frame
	_check(not light.shadow_enabled, "shadows can be turned off")
	prefs.reset()
	await process_frame
	_check(prefs.look == 1.0 and prefs.labels and prefs.hints, "reset restores the defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))
	_finish("SETTINGS")
