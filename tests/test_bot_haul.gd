extends "res://tests/harness.gd"

# Once the metal by its base is gone, the bot fetches more by humvee.


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_self_run, [false])
	Bot.level = 2
	(current_scene.get_node("Menu").get("_bot") as Button).pressed.emit()
	var deadline := Time.get_ticks_msec() + 15000
	await create_timer(0.5).timeout
	while Time.get_ticks_msec() < deadline and (Match.tick < 20 or Match.tick > 3000 or Ui.me() == null or Bot.side() == null):
		await process_frame
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	var bot := Bot.side()
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_dry, [bot.base_position(), Bot.HAUL_FROM])
	Simulated.send_command(director.debug_store, [bot.slot, 20, 0])
	for i in 3:
		Simulated.send_command(director.debug_spawn_soldier, [bot.slot])
	# A raid, a launcher or a bridge would take the units this is about. It wants to grow from here on, whatever it sees.
	Simulated.send_command(director.debug_plant_bridge, [bot.slot])
	await _ticks(60)
	var brain := current_scene.get_node("Bot") as Bot
	brain.strategist.set("_next", 1.0e9)
	brain.strategist.posture = BotStrategist.Posture.GROW
	brain.army.go_home()
	brain.strategist.humvees = 1
	var cars := func() -> Array: return Simulated.find_all(Humvee).filter(func(one: Humvee) -> bool: return one.slot == bot.slot and not one is Mlrs)
	await _until_bot(func() -> bool: return not cars.call().is_empty(), 90.0)
	_check(not cars.call().is_empty(), "with only far metal left it orders a humvee")
	if cars.call().is_empty():
		quit(1)
		return
	var ride: Humvee = cars.call()[0]
	var crew := func() -> Array: return Simulated.find_all(Worker).filter(func(one: Worker) -> bool: return one.ride == ride or one.truck == ride or one.board_for == ride)
	await _until_bot(func() -> bool: return ride.haul != Vector3.ZERO, 180.0)
	_check(ride.driver != null and ride.haul != Vector3.ZERO and not crew.call().is_empty(), "a soldier drives, and it hauls with %d workers, duty %d, metal at %s" % [crew.call().size(), ride.duty, brain._metal(bot)])
	_finish("BOT HAUL")
