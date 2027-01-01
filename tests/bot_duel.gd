extends "res://tests/harness.gd"

# Bot against bot, for tuning. One match, and a line with the winner and how long it took:
#   godot --headless --fixed-fps 30 --script res://tests/bot_duel.gd -- 2 1
# The numbers are the levels of the host's seat and the other one, 0 to 2. Two more, 0 to 4 as in BotStrategist.Posture, hold each
# side to one plan from LOCK_FROM to LOCK_TO. Before and after that both choose freely. tools/sims.sh runs many, to watch at /sims/.
# With SIM_BOOK set to a path, each match leaves a line there with what hurt the hearts.

const LONGEST := 1000.0
const LOCK_FROM := 120.0
const LOCK_TO := 360.0


class Held extends BotStrategist:
	var plan := 0

	func rate(facts: Dictionary, skill: Dictionary) -> Dictionary:
		var out := super(facts, skill)
		if Match.time >= LOCK_FROM and Match.time < LOCK_TO:
			for key: int in out:
				out[key] = 3.0 if key == plan else 0.0
		return out


func _run() -> void:
	var levels := OS.get_cmdline_user_args()
	level = false
	if not await _boot():
		return
	Simulated.send_command(director.debug_self_run, [false])
	var ours := int(levels[0])
	Bot.level = int(levels[1])
	(current_scene.get_node("Menu").get("_bot") as Button).pressed.emit()
	await create_timer(1.0).timeout
	while Ui.me() == null or Bot.side() == null or Match.tick > 3000:
		await process_frame
	me = Ui.me()
	director = Simulated.find_all(MatchDirector)[0]
	var theirs := current_scene.get_node("Bot") as Bot
	theirs.seat = 1 - me.slot
	var host := Bot.new()
	host.seat = me.slot
	host.skill = ours
	Simulated.send_command(director.debug_play, [float(Bot.LEVELS[ours].stray)])
	current_scene.add_child(host)
	# Nobody watches.
	for node in current_scene.get_children():
		if node is CanvasLayer and node.name != "Menu" or node.name in ["MacroRig", "Fx", "Orders", "Marks"]:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var whole := Rules.HEART_HP + Rules.GLASS_HP
	var hp := [whole, whole]
	var used := [{}, {}]
	# What each heart lost to guns, to rockets and to charges. Each takes much more at once than the one before does in a frame.
	var shot := [0, 0]
	var blown := [0, 0]
	var planted := [0, 0]
	var stopped := 0
	var slot := me.slot
	var time := 0.0
	var seats := [host, theirs]
	if levels.size() > 2:
		# Each bot starts afresh when it first sees the match.
		while host.says == "" or theirs.says == "":
			await process_frame
		for i in 2:
			var held := Held.new()
			held.plan = int(levels[2 + i])
			seats[i].strategist = held
	var feed: Node = null
	if OS.get_environment("SIM_FEED") != "":
		feed = preload("res://tests/match_feed.gd").new()
		feed.path = OS.get_environment("SIM_FEED")
		feed.bots = seats
		current_scene.add_child(feed)
	var locked := false
	var told := 0
	while not (current_scene.get_node("Menu").get("_again") as Button).visible and time < LONGEST:
		await process_frame
		if Simulated.find_all(Commander).size() < 2:
			continue
		time = Match.time
		# The end of the match clears them.
		stopped = maxi(stopped, Simulated.find_all(Dome).reduce(func(sum: int, one: Dome) -> int: return sum + one.intercepts, 0))
		for heart: Heart in Simulated.find_all(Heart):
			var lost := maxi(0, int(hp[heart.slot]) - heart.hp - heart.glass_hp) if heart.glass_hp > 0 else 0
			planted[heart.slot] += lost - lost % Rules.CHARGE_HEAVY
			lost %= Rules.CHARGE_HEAVY
			blown[heart.slot] += lost - lost % Rules.ROCKET_HEAVY
			shot[heart.slot] += lost % Rules.ROCKET_HEAVY
			hp[heart.slot] = heart.hp + heart.glass_hp
		if time >= LOCK_TO and not locked:
			locked = true
			var guns := seats.map(func(one: Bot) -> int: return one.soldiers(Bot.side(one.seat)).size())
			print("LOCK guns %d %d hearts %d %d" % [guns[0], guns[1], hp[slot], hp[1 - slot]])
		if int(time) / 60 > told:
			told = int(time) / 60
			_tell(host)
			_tell(theirs)
		used[0][BotStrategist.Posture.keys()[host.strategist.posture]] = true
		used[1][BotStrategist.Posture.keys()[theirs.strategist.posture]] = true
	var left := int(hp[slot]) - int(hp[1 - slot])
	print("DUEL %d %d %s at %.0f s, hearts %d %d, %s %s" % [ours, Bot.level, "none" if time >= LONGEST or left == 0 else "points1" if left > 0 and hp[1 - slot] > 5 else "points2" if left < 0 and hp[slot] > 5 else "first" if left > 0 else "second", time, hp[slot], hp[1 - slot], used[0].keys(), used[1].keys()])
	var book := FileAccess.open(OS.get_environment("SIM_BOOK") + ".%s" % OS.get_environment("SIM_NUMBER"), FileAccess.WRITE) if OS.get_environment("SIM_BOOK") != "" else null
	if book != null:
		book.store_line("time %.0f hearts %d %d guns %d %d rockets %d %d charges %d %d stopped %d failed_raids %d %d" % [time, hp[0], hp[1], shot[0], shot[1], blown[0], blown[1], planted[0], planted[1], stopped, host.army.failed, theirs.army.failed])
	if feed != null:
		var end := "none" if left == 0 or time >= LONGEST else "blue" if (left > 0) == (slot == 0) else "red"
		feed.finish(end)
		print("RESULT %s %d %d %d" % [end, time, hp[0], hp[1]])
	quit()


# How one side is doing.
func _tell(bot: Bot) -> void:
	var side := Bot.side(bot.seat)
	var truck := director.built_mlrs(bot.seat)
	var rides := Simulated.find_all(Humvee).filter(func(one: Humvee) -> bool: return one.slot == bot.seat and not one is Mlrs)
	print("AT %d seat %d guns %d hands %d metal %d arms %d fuel %d queue %s forge %s mode %d, launcher %s, humvees %s, %s" % [
		int(Match.time), bot.seat, bot.soldiers(side).size(), bot.workers(side).size(), int(director.metal_bank.get(bot.seat, 0)), int(director.arms_bank.get(bot.seat, 0)), int(director.fuel_bank.get(bot.seat, 0)), director.forge_queue.get(bot.seat, ""), director.machines_up(bot.seat), side.mode,
		"none" if truck == null else "%s arms %d driver %s river %.0f reach %s" % [Mlrs.State.keys()[truck.state], truck.arms, truck.driver != null, Rules.bank(truck.position), truck.in_range(truck.aim)],
		rides.map(func(one: Humvee) -> String: return "driver %s serves %s arms %d" % [one.driver != null, one.serves != null, one.arms]), bot.says])
