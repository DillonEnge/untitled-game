extends "res://tests/harness.gd"


func _run() -> void:
	if not await _boot():
		return
	await _ticks(4)
	var rules: Node = Simulated.find_all(load("res://rules.gd"))[0]
	var start := int(rules.get("weather"))
	Simulated.send_command(director.debug_set_weather, [1])
	await _ticks(6)
	_check(int(rules.get("weather")) == 1, "weather can change to rain")
	_check(current_scene.get_node_or_null("WeatherView") != null, "weather view stays in the casing scene")
	_check(current_scene.get_node_or_null("Glass") != null, "glass casing still contains the weather volume")
	_check(start == 0 or start == 1 or start == 2, "weather starts in the known list")
	_finish("STAGE6")
