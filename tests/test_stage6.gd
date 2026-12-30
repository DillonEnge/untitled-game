extends "res://tests/harness.gd"

# Rain and ponds slow a unit only where it stands in them, and only the host may set the weather.


func _run() -> void:
	if not await _boot():
		return
	await _ticks(4)
	var rules: Rules = Simulated.find_all(Rules)[0]
	var air: Air = Simulated.find_all(Air)[0]
	_check(current_scene.get_node_or_null("Glass") != null and current_scene.get_node("AirView").visible, "the glass holds the weather, and it is drawn")
	var spot := Vector3(120.0, 0.0, 90.0)
	_check(rules.pace(10.0, spot) == 10.0, "dry ground does not slow")
	_check(is_equal_approx(rules.pace(10.0, Vector3(77.0, 0.0, 35.0)), 10.0 * Rules.POND_SLOW), "a pond slows")
	_check(is_equal_approx(rules.pace(10.0, Vector3(-77.0, 0.0, 35.0)), 10.0 * Rules.POND_SLOW), "the same pond slows on the other bank")
	_check(rules.pace(10.0, Vector3(98.0, 0.0, 35.0)) == 10.0, "beside the pond does not slow")
	Simulated.send_command(director.debug_set_air, [spot, 40.0, 2.0, 0.0])
	await _ticks(30)
	_check(air.downpour(spot) > 0.0 and air.downpour(spot) < 0.9, "rain swells instead of switching on")
	await _ticks(90)
	_check(air.rains(spot) and is_equal_approx(rules.pace(10.0, spot), 10.0 * Rules.RAIN_SLOW), "a heavy cloud rains and slows what is under it")
	_check(rules.pace(10.0, Vector3(120.0, 0.0, -90.0)) == 10.0, "it stays dry elsewhere")
	var own: Soldier = null
	for s: Soldier in Simulated.find_all(Soldier):
		if s.team_slot == me.slot:
			own = s
	var hud := current_scene.get_node("Hud")
	await _possess(own)
	await _land()
	_check(not "slows you" in (hud._prompts as Label).text, "nothing is said on dry ground")
	Simulated.send_command(director.debug_teleport, [own, Vector3(76.5, 0.05, 30.0)])
	await _ticks(10)
	_check("Water slows you" in (hud._prompts as Label).text, "a wading soldier is told why it is slow")
	Simulated.send_command(director.debug_set_hour, [Air.NOON + Air.DAY * 0.5])
	await _ticks(4)
	_check(air.lamp().y < 0.0, "the hour can be set to night")
	_finish("STAGE6")
