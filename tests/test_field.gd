extends "res://tests/harness.gd"

# What links the field and the table: orders by radio from inside a soldier, marks of what it saw, the way in and out, and plans that
# get a worker at once.


func _run() -> void:
	if not await _boot():
		return
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3.ZERO, 400.0])
	var side := 1.0 if me.slot == 0 else -1.0
	var hud := current_scene.get_node("Hud")
	var rig := current_scene.get_node("MacroRig")
	var man := _own_soldier()
	var mate := _own_soldier(man)
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(10)
	var foe: Soldier = Simulated.find_all(Soldier).filter(func(one: Soldier) -> bool: return one.team_slot != me.slot)[0]
	for other: Soldier in Simulated.find_all(Soldier):
		if other.team_slot != me.slot:
			await _teleport(other, Vector3(-110.0 * side, 0.05, 70.0))

	# A plan, and with Shift somebody who builds it.
	Simulated.send_command(director.debug_store, [me.slot, 10, 0])
	for worker: Worker in Simulated.find_all(Worker):
		if worker.team_slot == me.slot:
			Simulated.send_command(me.send_rest, [worker])
	await _ticks(20)
	orders.selected = []
	orders.placing = "B"
	orders.place(root.get_camera_3d().unproject_position(Vector3.ZERO))
	await _ticks(10)
	_check(Simulated.find_all(Bridge).size() == 1 and _builders() == 0, "a click plans, and nobody goes")
	_check(orders.at_table() and Simulated.find_all(Worker).any(func(one: Worker) -> bool: return one.team_slot == me.slot and one.idle()), "a worker is idle")
	var shore := Vector3(70.0 * side, 0.0, 30.0)
	orders.placing = "M"
	orders.place(root.get_camera_3d().unproject_position(shore), true)
	await _ticks(10)
	_check(Simulated.find_all(Mlrs).size() == 1 and _builders() == 1, "with Shift an idle worker goes: %d, %s" % [_builders(), orders.refusal])

	# By radio. One follows, and goes where the player looks.
	await _teleport(man, Vector3(40.0 * side, 0.05, 0.0))
	await _teleport(mate, Vector3(42.0 * side, 0.05, 3.0))
	await _possess(man)
	await _land()
	_check((hud._needs as Control).visible and hud._vitals["health"][1].text == "%d/%d" % [man.hp, Rules.SOLDIER_HP], "the panel on foot shows pictures and numbers")
	await _press(KEY_G)
	_check(orders.listeners() == [mate], "the one who follows listens")
	_look_at(Vector3(25.0 * side, 0.0, 8.0))
	await _ticks(20)
	_check(orders.field_verb() == "go there", "bare ground means go there")
	await _press(KEY_X)
	_check(mate.duty == Soldier.Duty.MOVE and mate.flat(Vector3(25.0 * side, 0.0, 8.0)) > 1.0 and mate.goal.distance_to(Vector3(25.0 * side, 0.0, 8.0)) < 3.0, "X sends it there: %s" % mate.goal)
	_check(me.mode == Commander.Mode.POSSESSED, "and the player stays inside")
	await _until(func() -> bool: return mate.duty == Soldier.Duty.HOLD, 12.0)
	await _press(KEY_X)
	_check("Nobody listens" in orders.refusal, "nobody follows now")

	# An enemy at the crosshair.
	Simulated.send_command(director.debug_tough, [foe])
	Simulated.send_command(director.debug_tough, [mate])
	Simulated.send_command(director.debug_tough, [man])
	await _teleport(foe, Vector3(15.0 * side, 0.05, 0.0))
	await _press(KEY_G)
	await _aim_at(foe)
	_check(orders.aimed_at() == foe and orders.field_verb() == "attack", "an enemy at the crosshair means attack")
	await _press(KEY_X)
	_check(mate.duty == Soldier.Duty.ATTACK and mate.prey == foe, "X sends it at that one")
	_check(MonitorView.needs(me).is_empty() or hud._needs.get_child_count() > 0, "the needs of the base show on foot")

	# Holding Q looks up and leaves. The glasses remember what the soldier saw.
	await _aim_at(foe)
	await _ticks(30)
	_check(orders.scouted.facts().size() >= 1, "the glasses know the enemy the soldier sees")
	_key(KEY_Q, true)
	await _until(func() -> bool: return me.mode == Commander.Mode.TABLE, 6.0)
	_check(me.mode == Commander.Mode.TABLE, "holding Q leads back to the table")
	_key(KEY_Q, false)
	orders.stepping = 0
	await _ticks(10)
	_check(orders.scouted.facts().size() >= 1, "at the table that is still marked")
	await _until(func() -> bool: return orders.scouted.facts().is_empty(), BotKnowledge.GLASSES + 2.0)
	_check(orders.scouted.facts().is_empty(), "for a while")

	# To trouble, and in.
	var guard: Soldier = mate
	await _teleport(guard, Vector3(70.0 * side, 0.05, -30.0))
	orders.selected = [man]
	hud._map.alert = guard.position
	_point_at(Vector3(100.0 * side, 0.0, 60.0))
	await _press(KEY_SPACE)
	await _ticks(10)
	await _press(KEY_E)
	_check(me.possessed == guard, "Space and E step into the soldier nearest to the alert")
	await _land()
	_finish("FIELD")


func _builders() -> int:
	return Simulated.find_all(Worker).filter(func(one: Worker) -> bool: return one.team_slot == me.slot and one.task == "M" or one.task == "B").size()
