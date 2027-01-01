extends "res://tests/harness.gd"

# A match against the bot: it takes the other seat, earns metal, makes units and defends its base with no help. Either side can win.


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_self_run, [false])
	var menu := current_scene.get_node("Menu")
	_check((menu.get("_bot") as Button).is_visible_in_tree(), "the menu offers the bot")
	(menu.get("_bot") as Button).pressed.emit()
	await _start()
	var bot := Bot.side()
	_check(bot != null and Simulated.find_all(Commander).size() == 2, "the bot takes the other seat")
	if bot == null:
		quit(1)
		return
	_check(bot.slot != me.slot and me.is_owner and not bot.is_owner, "the player keeps theirs")
	await process_frame
	await process_frame
	_check(not (menu.get("_lobby") as Control).visible and (menu.get("_leave") as Button).visible, "the lobby closes, and the menu has a way out")
	var mine := _own_soldier()
	Simulated.send_command(bot.send_move, [mine, Vector3.ZERO])
	await _ticks(10)
	_check(mine.duty == Soldier.Duty.HOLD, "it cannot order the player's soldiers")
	# The match hands the player's keys and pointer to the bot's side as well.
	var spots := {}
	var same := 0
	for i in 60:
		await _ticks(10)
		spots[bot.focus.snapped(Vector3.ONE * 5.0)] = true
		same += 1 if bot.focus.distance_to(me.focus) < 1.0 else 0
	_check(spots.size() > 3 and same < 10, "its head looks about on its own: %d spots, %d of 60 times where the player looks" % [spots.size(), same])
	Simulated.send_command(director.add_bot, [0.0])
	await _ticks(10)
	_check(Simulated.find_all(Commander).size() == 2, "there is only ever one")

	# Several times, because a busy machine needs more than the minute one wait may take.
	for i in 4:
		await _until_bot(func() -> bool: return _count(Worker, bot.slot) >= 3 and _count(Soldier, bot.slot) >= 4, 240.0)
	_check(_count(Worker, bot.slot) >= 3 and _count(Soldier, bot.slot) >= 4, "it mines and makes units: %d workers and %d soldiers after %d s" % [_count(Worker, bot.slot), _count(Soldier, bot.slot), int(Match.time)])

	# A raider near its heart, in clear air.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _teleport(mine, bot.base_position() + Vector3(-55.0 if bot.slot == 0 else 55.0, 0.05, 30.0))
	await _until(func() -> bool: return not is_instance_valid(mine) or mine.hp <= 0, 80.0)
	_check(not is_instance_valid(mine) or mine.hp <= 0, "it kills a raider near its base")
	# No cloud hides them, or it could not call them back. New ones and a raid may be on their way meanwhile, so only these count.
	var out := _strays(bot)
	var began := Match.time
	while Match.time < began + 60.0 and not out.is_empty():
		Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
		await _ticks(30)
		var still := _strays(bot)
		out = out.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one in still)
	_check(out.is_empty(), "its soldiers go back to their line")

	await _break(me.slot)
	_check(MatchDirector.winner == MatchDirector.BOT, "the bot can win")
	_check(str((menu.get("_result") as Label).text).begins_with("You lose"), "the player is told")
	(menu.get("_again") as Button).pressed.emit()
	await _start()
	_check(Bot.side() != null, "New match is a rematch")
	await _break(1 - me.slot)
	_check(str((menu.get("_result") as Label).text).begins_with("You win"), "the player can win")
	(menu.get("_again") as Button).pressed.emit()
	await _start()
	menu.call("_leave_match")
	await _start(false)
	await _ticks(120)
	_check(Bot.side() == null and Simulated.find_all(Commander).size() == 1, "leaving ends it")
	_finish("BOT")


# Waits for the next match, and for the bot in it.
func _start(with_bot := true) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	await create_timer(0.5).timeout
	while Time.get_ticks_msec() < deadline and (Match.tick < 20 or Match.tick > 3000 or Ui.me() == null or (Bot.side() != null) != with_bot):
		await process_frame
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	Simulated.send_command(director.debug_level, [])
	await _ticks(4)


func _break(slot: int) -> void:
	var heart: Heart = Simulated.find_all(Heart).filter(func(one: Heart) -> bool: return one.slot == slot)[0]
	Simulated.send_command(director.debug_hurt_heart, [heart, Rules.GLASS_HP])
	await _ticks(4)
	Simulated.send_command(director.debug_hurt_heart, [heart, Rules.HEART_HP])
	var deadline := Time.get_ticks_msec() + 5000
	while not (current_scene.get_node("Menu").get("_again") as Button).visible and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame


func _count(kind: Script, slot: int) -> int:
	return Simulated.find_all(kind).filter(func(unit: Node3D) -> bool: return int(unit.get("team_slot")) == slot and int(unit.get("hp")) > 0).size()


func _strays(bot: Commander) -> Array:
	var brain := current_scene.get_node("Bot") as Bot
	var all := brain.call("_guards", bot) as Array
	var out := []
	for i in all.size():
		if (all[i] as Soldier).flat(brain.place(bot, i)) > Bot.STRAY:
			out.append(all[i])
	return out
