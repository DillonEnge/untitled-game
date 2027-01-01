extends "res://tests/harness.gd"

# How the bot holds its base: it digs trenches along its line, its soldiers stand in them, and it steps into one of them when a raid comes.


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_self_run, [false])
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
	Simulated.send_command(director.debug_clear_trees, [bot.base_position(), 90.0])
	Simulated.send_command(director.debug_store, [bot.slot, 30, 0])
	Simulated.send_command(director.debug_arm, [bot.slot, 60])
	for i in 3:
		Simulated.send_command(director.debug_spawn_soldier, [bot.slot])
	await _until(func() -> bool: return brain.says != "", 20.0)
	await _ticks(20)
	brain.strategist.set("_next", 1.0e9)
	brain.strategist.posture = BotStrategist.Posture.DEFEND
	var own := func() -> Array: return Simulated.find_all(Trench).filter(func(one: Trench) -> bool: return one.slot == bot.slot and one.built())
	for i in 2:
		await _until_bot(func() -> bool: return own.call().size() >= 1, 80.0)
	var lines := Simulated.find_all(Trench).filter(func(one: Trench) -> bool: return one.slot == bot.slot)
	_check(lines.size() == 3 and own.call().size() >= 1, "it plans three trenches and digs: %d of %d, at %d s" % [own.call().size(), lines.size(), int(Match.time)])
	# The others take as long again each.
	var from := brain.place(bot, 0) * Vector3(1.0, 0.0, 0.0) - Vector3(0.0, 0.0, Bot.DUG)
	Simulated.send_command(director.debug_dig, [bot.slot, from, from + Vector3(0.0, 0.0, Bot.DUG * 2.0)])
	var rules: Rules = Simulated.find_all(Rules)[0]
	var low := func() -> int: return brain.soldiers(bot).filter(func(one: Soldier) -> bool: return rules.dip(one.position) < -0.4).size()
	await _until(func() -> bool: return low.call() >= 4, 40.0)
	_check(low.call() >= 4, "its soldiers stand in it: %d" % low.call())
	_check(bot.mode == Commander.Mode.TABLE, "it stays at the table while nobody comes")

	var raider := _own_soldier()
	var out := -1.0 if bot.slot == 0 else 1.0
	Simulated.send_command(director.debug_teleport, [raider, bot.base_position() + Vector3(62.0 * out, 0.0, 0.0)])
	# Digging took minutes, and a cloud that came up since would hide the raider or keep the bot out of its soldiers.
	for i in 20:
		Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
		await _until(func() -> bool: return bot.mode == Commander.Mode.POSSESSED, 1.0)
	_check(bot.mode == Commander.Mode.POSSESSED and brain.army.state == BotArmy.State.GUARD, "a raider in sight brings it into a guard")
	await _until(func() -> bool: return not is_instance_valid(raider) or raider.hp <= 0, 30.0)
	_check(not is_instance_valid(raider) or raider.hp <= 0, "the raider dies")
	await _until(func() -> bool: return bot.mode == Commander.Mode.TABLE, 30.0)
	_check(bot.mode == Commander.Mode.TABLE, "then it goes back to the table")
	_finish("BOT_GUARD")
