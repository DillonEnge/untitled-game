extends "res://tests/harness.gd"

# Plans a surface pipe, lets a worker finish it, checks the oil flow, then damage, patch, and ruin.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var bank := Rules.RIVER_HX + 1.0
	var own := bank if me.slot == 0 else -bank
	await _place(KEY_P, Vector3(-own, 0.0, 0.0))
	_check(_pipes().is_empty(), "the enemy bank does not take a pipe plan")
	await _place(KEY_P, Vector3(own, 0.0, 8.0))
	await _place(KEY_P, Vector3(own, 0.0, 0.0))
	_check(_pipes().size() == 1, "a side has one pipe plan at a time")
	if _pipes().is_empty():
		quit(1)
		return
	var pipe: Pipe = _pipes()[0]
	_check(absf(pipe.position.z) < 0.5, "pressing P again moves the plan")
	_check(not pipe.built(), "the plan starts unfinished")
	_check(pipe.line.size() >= 4 and pipe.line[0].distance_to(pipe.position) < 0.1, "the pipe starts at its pump")
	_check(absf(pipe.line[-1].z - Rules.MACHINE_Z) < 0.1 and absf(absf(pipe.line[-1].x) - Rules.BASE_X) < Rules.MACHINE_HALF + 1.0, "it ends at the front of the still")
	var look := pipe.get_node("Look") as PipeView
	await _ticks(4)
	_check(look.laid == 0 and look.count > 10, "a plan has no pipe laid")
	_check((look.get_node("Ghost").get_child(0) as Node3D).global_position.distance_to(pipe.line[0]) < 0.1, "a moved plan is drawn where it is")
	var half_laid := false
	Simulated.send_command(director.debug_store, [me.slot, 1, Rules.CAN])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the pipe")
	await _put_to_build("P")
	var built := 0
	while is_instance_valid(pipe) and not pipe.built() and built < 480:
		await _ticks(60)
		half_laid = half_laid or (look.laid > 0 and look.laid < look.count)
		built += 1
	if not is_instance_valid(pipe) or not pipe.built():
		print("pipe metal %s hp %s z %s" % [pipe.metal if is_instance_valid(pipe) else -1, pipe.hp if is_instance_valid(pipe) else -1, pipe.position.z if is_instance_valid(pipe) else 0.0])
		for worker: Worker in Simulated.find_all(Worker):
			print("worker s%d %s carry %d at %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])
	_check(is_instance_valid(pipe) and pipe.built(), "a worker finishes the pipe with carried metal")
	if not is_instance_valid(pipe) or not pipe.built():
		quit(1)
		return
	await _ticks(4)
	_check(half_laid and look.laid == look.count, "each load lays more of the pipe")
	_check((look.find_child("wheel", true, false) as Node3D).is_visible_in_tree(), "the pump stands at the river")
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	# Fog would keep the player out.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	await _ticks(4)
	_point_at(soldier.global_position)
	await _press(KEY_E)
	await _land()
	soldier = me.possessed
	if soldier == null:
		_check(false, "a soldier is possessed")
		quit(1)
		return
	var stand := pipe.near_point(Vector3(40.0 if me.slot == 0 else -40.0, 0.05, pipe.position.z + 3.0))
	stand += Vector3(0.0, 0.05, 3.0)
	await _teleport(soldier, stand)
	await _until(func() -> bool: return pipe.oil > 10, 20.0)
	_look_at(pipe.near_point(soldier.position) + Vector3(0.0, 0.15, 0.0))
	_mouse(true)
	var hurt := 0
	while is_instance_valid(pipe) and pipe.hp >= Rules.PIPE_HP and hurt < 40:
		await _ticks(10)
		hurt += 1
	_mouse(false)
	_check(is_instance_valid(pipe) and pipe.hp < Rules.PIPE_HP, "shots damage the pipe")
	_check(is_instance_valid(pipe) and not pipe.flowing(), "a damaged pipe stops flowing")
	await _ticks(4)
	_check(look._burst.visible, "a damaged pipe shows where it is torn")
	var torn := pipe.tear
	_check(Vector2(torn.x - soldier.position.x, torn.z - soldier.position.z).length() < 4.0, "it tears where it was shot")
	var gap := torn - look._burst.global_position
	_check(Vector2(gap.x, gap.z).length() < Rules.PIPE_PIECE * 1.6, "the leak is where a worker is sent to")
	# With nobody left to repair it, the pipe has to stay dry.
	await _dismiss_workers()
	_look_at(pipe.near_point(soldier.position) + Vector3(0.0, 0.15, 0.0))
	_mouse(true)
	hurt = 0
	while is_instance_valid(pipe) and pipe.hp >= Rules.PIPE_HP and hurt < 40:
		await _ticks(10)
		hurt += 1
	_mouse(false)
	await _ticks(4)
	var held := int(director.oil_bank.get(me.slot, 0))
	var inside := pipe.oil
	await _ticks(300)
	_check(inside > 0 and pipe.oil < inside, "the oil runs out of a torn pipe: %d L, then %d L" % [inside, pipe.oil])
	var spills := current_scene.find_children("*", "SpillView", true, false)
	_check(not spills.is_empty() and Array((spills[-1] as SpillView).depth).max() > 0.01, "and lies on the ground")
	_check(is_instance_valid(pipe) and pipe.hp < Rules.PIPE_HP and int(director.oil_bank.get(me.slot, 0)) == held, "a damaged pipe adds no oil")
	Simulated.send_command(director.debug_store, [me.slot, 1, 0])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	Simulated.send_command(director.debug_fill_ore, [me.slot])
	await _ticks(4)
	await _until(func() -> bool: return _own_worker() != null, 40.0)
	# Tasks are given from the table. A cloud would shut the way back.
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	_look_at(FocusHead.seat(me.slot))
	await _ticks(4)
	await _press(KEY_Q)
	await _land_table()
	_check(me.mode == Commander.Mode.TABLE, "the player is back at the table")
	orders._assign([_own_worker()], pipe, pipe.position)
	_check((orders.flashes[-1].at as Vector3).distance_to(pipe.tear) < 1.0, "the order to patch it shows at the leak")
	await _ticks(4)
	var patched := 0
	while is_instance_valid(pipe) and pipe.hp < Rules.PIPE_HP and patched < 240:
		await _ticks(60)
		patched += 1
	if not is_instance_valid(pipe) or not pipe.flowing():
		print("patch pipe hp %s metal %s" % [pipe.hp if is_instance_valid(pipe) else -1, pipe.metal if is_instance_valid(pipe) else -1])
		for worker: Worker in Simulated.find_all(Worker):
			print("worker s%d %s carry %d at %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])
		for deposit: Deposit in Simulated.find_all(Deposit):
			print("deposit %d left %d at %.1f %.1f" % [deposit.deposit_id, deposit.remaining, deposit.position.x, deposit.position.z])
	_check(is_instance_valid(pipe) and pipe.flowing(), "a worker patches the damaged pipe")
	var oil := 0
	for d: MatchDirector in Simulated.find_all(MatchDirector):
		oil = int(d.oil_bank.get(me.slot, 0))
	var flowed := 0
	while flowed < 40:
		var now := 0
		for d: MatchDirector in Simulated.find_all(MatchDirector):
			now = int(d.oil_bank.get(me.slot, 0))
		if now > oil:
			break
		await _ticks(60)
		flowed += 1
	var after := 0
	for d: MatchDirector in Simulated.find_all(MatchDirector):
		after = int(d.oil_bank.get(me.slot, 0))
	_check(after > oil and pipe.oil == pipe.holds(), "a finished pipe fills up and moves oil into the bank: %d L in it" % pipe.oil)
	await _possess(soldier)
	await _land()
	_look_at(pipe.near_point(soldier.position) + Vector3(0.0, 0.15, 0.0))
	_mouse(true)
	var deadline := Time.get_ticks_msec() + 40000
	while not _pipes().is_empty() and Time.get_ticks_msec() < deadline:
		await _ticks(10)
	_mouse(false)
	await _ticks(6)
	_check(_pipes().is_empty(), "enough shots bring the pipe down")
	_finish("PIPE")


func _pipes() -> Array:
	return Simulated.find_all(Pipe)
