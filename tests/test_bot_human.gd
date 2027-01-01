extends "res://tests/harness.gd"

# The bot has the limits of a player: something new takes a while to come to its mind, and it orders nobody whom thick fog hides.


func _run() -> void:
	if not await _boot():
		return
	Bot.level = 2
	(current_scene.get_node("Menu").get("_bot") as Button).pressed.emit()
	var deadline := Time.get_ticks_msec() + 15000
	await create_timer(0.5).timeout
	while Time.get_ticks_msec() < deadline and (Match.tick < 20 or Match.tick > 3000 or Ui.me() == null or Bot.side() == null):
		await process_frame
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	var bot := Bot.side()
	var brain := current_scene.get_node("Bot") as Bot
	Simulated.send_command(director.debug_level, [])
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_plant_bridge, [bot.slot])
	for i in 4:
		Simulated.send_command(director.debug_spawn_soldier, [bot.slot])
	await _until(func() -> bool: return brain.army.way_over() != null, 5.0)
	await _ticks(300)
	var quick := 1000.0
	for i in 3:
		Simulated.send_command(director.debug_break_bridges, [])
		await _until(func() -> bool: return Simulated.find_all(Bridge).is_empty(), 5.0)
		var broke := Match.time
		await _until(func() -> bool: return not Simulated.find_all(Bridge).is_empty(), 30.0)
		quick = minf(quick, Match.time - broke)
		Simulated.send_command(director.debug_plant_bridge, [bot.slot])
		await _until(func() -> bool: return brain.army.way_over() != null, 5.0)
		await _ticks(120)
	_check(quick >= 1.4 and quick < 20.0, "a broken bridge is planned again after %.1f s at the soonest" % quick)

	# Everything is in fog. Whoever has nothing to do stays that way.
	var worker := brain.workers(bot).filter(func(one: Worker) -> bool: return one.belt <= 0.0)[0] as Worker
	var fog := func(thick: float) -> void: Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, thick])
	fog.call(1.0)
	await _ticks(4)
	_check(bot.in_fog(worker), "the fog hides its worker")
	Simulated.send_command(bot.send_rest, [worker])
	await _until(func() -> bool: return worker.idle(), 5.0)
	var began := Match.time
	var hidden := true
	while Match.time < began + 12.0:
		fog.call(1.0)
		await _ticks(5)
		hidden = hidden and worker.idle()
	_check(hidden, "it gives no order to a worker it cannot see")
	# In the middle of a raid it is in a soldier, and orders nobody until it is back at the table.
	var table := 0.0
	var last := Match.time
	while worker.idle() and table < 20.0 and Match.time < began + 200.0:
		fog.call(0.0)
		await _ticks(5)
		if bot.mode == Commander.Mode.TABLE:
			table += Match.time - last
		last = Match.time
	_check(not worker.idle(), "and puts it to work once the air is clear")
	_finish("BOT_HUMAN")
