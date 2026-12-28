extends "res://tests/harness.gd"

# Joins the sim host and plays slot 1 with the same bot.

const PORT := 47127


func _run() -> void:
	if not await _boot():
		return
	var purr := root.get_node("Purr")
	purr.bind_address = "127.0.0.1"
	purr.godot_network = true
	Session.join("127.0.0.1:%d" % PORT)
	var joined := Time.get_ticks_msec() + 20000
	var me: Commander = null
	while Time.get_ticks_msec() < joined:
		await process_frame
		if purr.status.get("state", 0) != 2 or purr.status.get("server", true):
			continue
		for commander: Commander in Simulated.find_all(Commander):
			if commander.is_owner:
				me = commander
				break
		if me != null:
			break
	if me == null:
		printerr("Client never owned a commander")
		quit(1)
		return
	print("SIM CLIENT slot %d soldiers %d" % [me.slot, Simulated.find_all(Soldier).size()])
	var bot: RefCounted = load("res://tests/sim_bot.gd").new()
	bot.set("tree", self)
	bot.set("host", true)
	await bot.run()
	quit(0)
