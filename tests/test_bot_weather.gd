extends "res://tests/harness.gd"

# The bot moves the weather: a rocket opens the clouds that hide its raid, and steam from a pond hides its launcher.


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
	var brain := current_scene.get_node("Bot") as Bot
	var air: Air = Simulated.find_all(Air)[0]
	Simulated.send_command(director.debug_level, [])
	Simulated.send_command(director.debug_plant_bridge, [bot.slot])
	Simulated.send_command(director.debug_plant_mlrs, [bot.slot])
	Simulated.send_command(director.debug_arm, [bot.slot, 60])
	Simulated.send_command(director.debug_store, [bot.slot, 20, 0])
	for i in 7:
		Simulated.send_command(director.debug_spawn_soldier, [bot.slot])
	await _ticks(60)
	brain.strategist.set("_next", 1.0e9)
	brain.strategist.posture = BotStrategist.Posture.SIEGE
	await _until(func() -> bool: return director.built_mlrs(bot.slot) != null and director.built_mlrs(bot.slot).state == Mlrs.State.DEPLOYED, 60.0)
	var truck := director.built_mlrs(bot.slot)
	_check(truck != null and truck.state == Mlrs.State.DEPLOYED and truck.driver != null, "its launcher is up")
	if truck == null:
		quit(1)
		return

	# Steam, once the wind is right. A day later the lamp stands the same and the wind blows another way.
	var right := false
	for day in range(1, 300):
		Simulated.send_command(director.debug_set_hour, [Air.NOON + day * Air.DAY])
		await _ticks(3)
		if Air.pond_spots().any(func(spot: Vector3) -> bool: return Bot._shades(air, Vector3(spot.x if bot.slot == 0 else -spot.x, 0.0, spot.z), truck.position, bot.slot)):
			right = true
			break
	_check(right, "on some days the wind takes steam before its launcher")
	Simulated.send_command(director.debug_store, [bot.slot, 0, 60])
	await _until(func() -> bool: return brain.workers(bot).any(func(one: Worker) -> bool: return one.task == "S"), 20.0)
	_check(brain.workers(bot).any(func(one: Worker) -> bool: return one.task == "S"), "it sends a worker to boil a pond")
	await _until(func() -> bool: return not brain.workers(bot).any(func(one: Worker) -> bool: return one.task == "S"), 100.0)
	_check(not brain.workers(bot).any(func(one: Worker) -> bool: return one.task == "S"), "and back to work after one can")

	# A raid that stands under a cloud.
	brain.strategist.posture = BotStrategist.Posture.RAID
	Simulated.send_command(director.debug_arm, [bot.slot, 60])
	var burst := false
	var began := Match.time
	while bot.mode == Commander.Mode.TABLE and Match.time < began + 150.0:
		if not burst:
			# Closed all over, until the first rocket.
			Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.9, 0.0])
		for rocket: Rocket in Simulated.find_all(Rocket):
			burst = burst or rocket.high and rocket.slot == bot.slot
		await _ticks(5)
	_check(burst, "it fires into the clouds over its raid")
	_check(bot.mode != Commander.Mode.TABLE, "and steps into a soldier through the hole, %.0f s in" % (Match.time - began))
	_finish("BOT_WEATHER")
