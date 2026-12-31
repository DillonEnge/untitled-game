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
		_check(root.get_visible_rect().encloses((current_scene.get_node("Hud")._top as Control).get_global_rect()), "the top bar fits in %s: %s" % [size, (current_scene.get_node("Hud")._top as Control).size])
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
	for page: String in menu._pages:
		menu.toggle()
		menu._show_page(page)
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(560, 300)]:
			root.size = size
			for i in 4:
				await process_frame
			_check(root.get_visible_rect().encloses((menu.get("_sheet") as Control).get_global_rect()), "the %s page fits in %s" % [page, size])
		menu.toggle()
	root.size = Vector2i(1280, 720)
	var light := current_scene.get_node("DirectionalLight3D") as DirectionalLight3D
	var air := (current_scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	var mirror := current_scene.get_node("MirrorView") as SubViewport
	_check(prefs.quality == prefs.Quality.AUTO and root.msaa_3d == Viewport.MSAA_2X and air.glow_enabled and current_scene.get_node("SkyView")._corners.visible and mirror.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "a new player starts on Auto, with everything on")
	menu._picks["quality"].item_selected.emit(menu._picks["quality"].get_item_index(prefs.Quality.LOW))
	await process_frame
	await process_frame
	_check(is_equal_approx(root.scaling_3d_scale, 0.7) and root.msaa_3d == Viewport.MSAA_DISABLED and not air.glow_enabled and mirror.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Low makes the picture cheaper")
	_check(current_scene.get_node("AirView").visible and light.shadow_enabled, "Low keeps the clouds and the shadows")
	prefs.choose("shadows", 0)
	await process_frame
	await process_frame
	_check(not light.shadow_enabled and prefs.quality == prefs.Quality.CUSTOM and prefs.clouds == 2, "one change makes the preset Custom and keeps the rest")
	prefs.choose("bright", 1.1)
	prefs.choose("limit", 60)
	prefs.load_prefs()
	_check(prefs.shadows == 0 and prefs.quality == prefs.Quality.CUSTOM and prefs.limit == 60 and is_equal_approx(prefs.bright, 1.1) and Engine.max_fps == 60, "settings are saved")
	prefs.choose("limit", 0)
	for i in 9:
		prefs.measure(20.0)
	_check(prefs.dropped == 0, "a chosen preset never changes by itself")
	prefs.choose("quality", prefs.Quality.AUTO)
	for i in 4:
		prefs.measure(20.0)
	_check(prefs.dropped == 1 and prefs.now("clouds") == 1 and is_equal_approx(prefs.now("res"), 1.0), "a slow machine loses cloud detail first")
	prefs.measure(60.0)
	for i in 60:
		prefs.measure(20.0)
	_check(prefs.dropped == prefs.DROPS.size() and prefs.now("clouds") == 2 and prefs.now("shadows") == prefs.PRESETS[prefs.Quality.HIGH].shadows, "Auto stops at its lowest step")
	prefs.choose("msaa", 2)
	_check(prefs.quality == prefs.Quality.CUSTOM and is_equal_approx(prefs.res, 0.6), "a change under Auto keeps what is in use")
	# A file from before the presets.
	var old := ConfigFile.new()
	old.set_value("play", "shadows", false)
	old.set_value("play", "look", 1.5)
	old.save(prefs.path)
	prefs.reset()
	old.save(prefs.path)
	prefs.load_prefs()
	_check(prefs.shadows == 0 and prefs.look == 1.5 and prefs.quality == prefs.Quality.CUSTOM, "an older settings file still loads")
	prefs.choose("colors", 1)
	_check(Ui.team(1) == Ui.ORANGE and BoardView.team(1) != BoardView.team(0), "the second player can be orange")
	prefs.reset()
	await process_frame
	_check(prefs.look == 1.0 and prefs.labels and prefs.hints and prefs.quality == prefs.Quality.AUTO and not Ui.orange, "reset restores the defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))
	_finish("SETTINGS")
