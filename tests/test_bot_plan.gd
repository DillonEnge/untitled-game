extends "res://tests/harness.gd"

# What the bot decides, and the siege it runs: a launcher by the river, a soldier in it, a salvo at the heart, and a humvee that serves it.

const EVEN := {"time": 200, "metal": 5, "arms": 40, "hands": 4, "guns": 8, "foes": 8, "prey": 0, "near": 0, "alarm": false, "fog": 0.0, "failed": 0, "bridge": true, "launcher": false, "enemy_launcher": false, "glass": 24, "enemy_glass": 24, "left": 600, "ahead": 0}


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_self_run, [false])
	_choices()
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
	_check(absf(bot.bot_stray - float(Bot.LEVELS[2].stray)) < 0.001, "the level sets its aim")
	Simulated.send_command(director.debug_level, [])
	# With a bridge there, its workers go to the launcher at once.
	Simulated.send_command(director.debug_plant_bridge, [bot.slot])
	Simulated.send_command(director.debug_store, [bot.slot, 40, 0])
	Simulated.send_command(director.debug_arm, [bot.slot, 60])
	for i in 6:
		Simulated.send_command(director.debug_spawn_soldier, [bot.slot])
	# It wants a siege from here on, whatever it sees. Without an alarm it does not think again.
	await _ticks(60)
	brain.strategist.set("_next", 1.0e9)
	brain.strategist.posture = BotStrategist.Posture.SIEGE
	# Its first plan may have been a raid, which would have it out in a soldier.
	brain.army.go_home()
	brain.strategist.humvees = 1
	await _until_bot(func() -> bool: return director.built_mlrs(bot.slot) != null, 170.0)
	var truck := director.built_mlrs(bot.slot)
	_check(truck != null, "it builds a launcher: %s, %d hands %s, launchers %d, metal %d, at %d s" % [brain.says.left(60), brain.workers(bot).size(), brain.workers(bot).map(func(one: Worker) -> String: return one.task), Simulated.find_all(Mlrs).size(), int(director.metal_bank.get(bot.slot, 0)), int(Match.time)])
	if truck == null:
		quit(1)
		return
	await _until_bot(func() -> bool: return truck.state == Mlrs.State.DEPLOYED and truck.driver != null, 85.0)
	_check(truck.can_fire() and truck.aim.distance_to(BotArmy.heart(me.slot).position) < 5.0, "it is crewed, deployed and aimed at the heart")
	await _until_bot(func() -> bool: return not Simulated.find_all(Rocket).is_empty(), 30.0)
	_check(not Simulated.find_all(Rocket).is_empty(), "it fires")
	await _until_bot(func() -> bool: return Simulated.find_all(Humvee).any(func(one: Humvee) -> bool: return one.slot == bot.slot and not one is Mlrs and one.serves == truck), 100.0)
	_check(Simulated.find_all(Humvee).any(func(one: Humvee) -> bool: return one.slot == bot.slot and not one is Mlrs and one.serves == truck), "a humvee brings it arms")

	# Home again, with a guard on each place of the line.
	var guards := brain.soldiers(bot).filter(func(one: Soldier) -> bool: return one.ride == null)
	for i in guards.size():
		Simulated.send_command(director.debug_teleport, [guards[i], brain.place(bot, i) + Vector3(0.0, 0.05, 0.0)])
	var shelter := brain.shelter(bot)
	Simulated.send_command(bot.send_drive, [truck, shelter])
	await _until(func() -> bool: return truck.flat(shelter) <= 1.7, 60.0)
	_check(truck.flat(shelter) <= 1.7, "it gets home past the guards: %.1f m off, %d guards" % [truck.flat(shelter), guards.size()])
	_finish("BOT_PLAN")


func _choices() -> void:
	var easy: Dictionary = Bot.LEVELS[0]
	var hard: Dictionary = Bot.LEVELS[2]
	_check(_best({"guns": 2, "hands": 1, "bridge": false}, hard) == BotStrategist.Posture.GROW, "with little it grows")
	_check(_best({"foes": 1}, hard) == BotStrategist.Posture.RAID, "it raids when it is stronger")
	_check(_best({"near": 8}, hard) == BotStrategist.Posture.DEFEND, "it defends when many are close")
	_check(_best({"failed": 2, "fog": 1.0, "metal": 10}, hard) == BotStrategist.Posture.SIEGE, "after failed raids and in fog it lays siege")
	_check(_best({"failed": 2, "fog": 1.0, "metal": 10}, easy) != BotStrategist.Posture.SIEGE, "an easy one never does")
	_check(_best({"left": 100, "ahead": 5}, hard) == BotStrategist.Posture.DEFEND, "ahead near the end it sits tight")
	_check(_best({"left": 100, "ahead": -5}, hard) == BotStrategist.Posture.RAID, "behind near the end it attacks")
	_check(_best({"enemy_glass": 0}, hard) == BotStrategist.Posture.DEFEND, "with the enemy glass broken it holds on")
	_check(_best({"glass": 0, "near": 8}, hard) == BotStrategist.Posture.RAID, "with its own broken it stakes everything")


func _best(change: Dictionary, skill: Dictionary) -> int:
	var mind := BotStrategist.new()
	mind.temper = BotStrategist.Temper.CAREFUL
	var facts := EVEN.merged(change, true)
	var scores := mind.rate(facts, skill)
	return scores.keys().reduce(func(a: int, b: int) -> int: return a if scores[a] >= scores[b] else b)
