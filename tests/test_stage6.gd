extends SceneTree

var failed := false


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_run.call_deferred()


func _run() -> void:
	if not await _boot():
		return
	await _ticks(4)
	var rules: Node = Simulated.find_all(load("res://rules.gd"))[0]
	var start := int(rules.get("weather"))
	var director: Node = Simulated.find_all(load("res://battlefield/match_director.gd"))[0]
	Simulated.send_command(director.debug_set_weather, [1])
	await _ticks(6)
	_check(int(rules.get("weather")) == 1, "weather can change to rain")
	_check(int(rules.get("weather_changes")) >= 1, "weather change is counted")
	_check(current_scene.get_node_or_null("WeatherView") != null, "weather view stays in the casing scene")
	_check(current_scene.get_node_or_null("Glass") != null, "glass casing still contains the weather volume")
	_check(start == 0 or start == 1 or start == 2, "weather starts in the known list")
	if not failed:
		print("STAGE6 PASS")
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
