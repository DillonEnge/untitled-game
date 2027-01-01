extends "res://tests/harness.gd"

# The bot's raid: soldiers gather at a bridge, it steps into one of them, breaks the enemy glass, and goes back to its table.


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
	Simulated.send_command(director.debug_plant_bridge, [bot.slot])
	for i in 4:
		Simulated.send_command(director.debug_spawn_soldier, [bot.slot])
	var mine := _own_soldier()
	Simulated.send_command(bot.steer, [Vector3.ZERO, Vector3.ZERO, true])
	Simulated.send_command(me.steer, [Vector3.ZERO, Vector3.ZERO, true])
	await _ticks(10)
	_check(bot.mode == Commander.Mode.TABLE and mine.duty == Soldier.Duty.HOLD, "steering does nothing from the table, or for a player")

	# It calls a raid off while clouds hide its soldiers.
	for i in 24:
		Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
		await _until(func() -> bool: return bot.mode == Commander.Mode.POSSESSED, 5.0)
	var body := bot.possessed
	_check(body != null and body.team_slot == bot.slot, "it steps into one of its own soldiers")
	if body == null:
		quit(1)
		return
	_check(body.possessed_by == MatchDirector.BOT and body.owner_id == 0, "nobody else can take that one")
	_check(me.mode == Commander.Mode.TABLE and Ui.me() == me, "the player stays at the table")
	var led := func() -> bool: return body.duty == Soldier.Duty.STEERED and brain.soldiers(bot).any(func(one: Soldier) -> bool: return one.leader == body)
	await _until(led, 2.0)
	_check(led.call(), "it walks, and others follow")

	var glass := BotArmy.heart(me.slot)
	# Whole glass takes more than one raid. This much takes the charges of two, and some rounds, as not all four may get there.
	Simulated.send_command(director.debug_hurt_heart, [glass, Rules.GLASS_HP - 2 * Rules.CHARGE_HEAVY - 8])
	var planted := [0]
	var count := func() -> void: planted[0] = maxi(planted[0], Simulated.find_all(Charge).size())
	process_frame.connect(count)
	# A cloud that drifts by would cut the bot off. If the first raid falls, the next one has to walk there as well.
	for i in 40:
		Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
		await _until(func() -> bool: return glass.glass_hp <= 0, 5.0)
	process_frame.disconnect(count)
	_check(planted[0] >= 2, "the raid plants its charges together: %d" % planted[0])
	_check(glass.glass_hp <= 0, "the raid breaks the glass")
	# Charges left over may reach the heart itself. Then the match is over, and nobody is in a soldier.
	var back := func() -> bool: return Bot.side() == null or Bot.side().mode == Commander.Mode.TABLE
	await _until(back, 60.0)
	_check(back.call(), "it goes back to the table")
	await _ticks(10)
	_check(Bot.side() == null or not is_instance_valid(body) or body.hp <= 0 or body.possessed_by != MatchDirector.BOT or bot.possessed == body, "the body is free again")
	_finish("BOT_RAID")
