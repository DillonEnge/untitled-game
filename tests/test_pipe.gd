extends "res://tests/harness.gd"

# Plans a surface pipe, lets a worker finish it, checks the oil flow, then damage, patch, and ruin.


func _run() -> void:
	if not await _boot():
		return
	var bank := Rules.RIVER_HX + 1.0
	var own := bank if me.slot == 0 else -bank
	_point_at(Vector3(-own, 0.0, 0.0))
	await _press(KEY_P)
	_check(_pipes().is_empty(), "the enemy bank does not take a pipe plan")
	_point_at(Vector3(own, 0.0, 8.0))
	await _press(KEY_P)
	_point_at(Vector3(own, 0.0, 0.0))
	await _press(KEY_P)
	_check(_pipes().size() == 1, "a side has one pipe plan at a time")
	if _pipes().is_empty():
		quit(1)
		return
	var pipe: Pipe = _pipes()[0]
	_check(absf(pipe.position.z) < 0.5, "pressing P again moves the plan")
	_check(not pipe.built(), "the plan starts unfinished")
	Simulated.send_command(director.debug_store, [me.slot, 1, 1])
	Simulated.send_command(director.debug_order, [me.slot, "W"])
	var born := 0
	while Simulated.find_all(Worker).is_empty() and born < 40:
		await _ticks(60)
		born += 1
	_check(not Simulated.find_all(Worker).is_empty(), "the forge makes a worker to build the pipe")
	var built := 0
	while is_instance_valid(pipe) and not pipe.built() and built < 480:
		await _ticks(60)
		built += 1
	if not is_instance_valid(pipe) or not pipe.built():
		print("pipe metal %s hp %s z %s" % [pipe.metal if is_instance_valid(pipe) else -1, pipe.hp if is_instance_valid(pipe) else -1, pipe.position.z if is_instance_valid(pipe) else 0.0])
		for worker: Worker in Simulated.find_all(Worker):
			print("worker s%d %s carry %d at %.1f %.1f" % [worker.team_slot, Worker.Job.find_key(worker.job), worker.carry_metal, worker.position.x, worker.position.z])
	_check(is_instance_valid(pipe) and pipe.built(), "a worker finishes the pipe with carried metal")
	if not is_instance_valid(pipe) or not pipe.built():
		quit(1)
		return
	var soldier: Soldier = null
	for unit: Soldier in Simulated.find_all(Soldier):
		if unit.team_slot == me.slot:
			soldier = unit
			break
	_point_at(soldier.global_position)
	await _press(KEY_E)
	await _land()
	soldier = me.possessed
	if soldier == null:
		_check(false, "a soldier is possessed")
		quit(1)
		return
	var stand := pipe.near_point(Vector3(40.0 if me.slot == 0 else -40.0, 0.05, pipe.position.z + 3.0))
	stand.z = pipe.position.z + 3.0
	stand.y = 0.05
	await _teleport(soldier, stand)
	_look_at(pipe.near_point(soldier.position) + Vector3(0.0, 0.15, 0.0))
	_mouse(true)
	var hurt := 0
	while is_instance_valid(pipe) and pipe.hp >= Rules.PIPE_HP and hurt < 40:
		await _ticks(10)
		hurt += 1
	_mouse(false)
	_check(is_instance_valid(pipe) and pipe.hp < Rules.PIPE_HP, "shots damage the pipe")
	_check(is_instance_valid(pipe) and not pipe.flowing(), "a damaged pipe stops flowing")
	var held := 0
	for d: MatchDirector in Simulated.find_all(MatchDirector):
		held = int(d.oil_bank.get(me.slot, 0))
	var quiet := 0
	var leaked := false
	while quiet < int(Rules.PIPE_FLOW * 120.0) + 30 and is_instance_valid(pipe):
		if pipe.hp >= Rules.PIPE_HP:
			_look_at(pipe.near_point(soldier.position) + Vector3(0.0, 0.15, 0.0))
			_mouse(true)
			var again := 0
			while is_instance_valid(pipe) and pipe.hp >= Rules.PIPE_HP and again < 40:
				await _ticks(10)
				again += 1
			_mouse(false)
			for d: MatchDirector in Simulated.find_all(MatchDirector):
				held = int(d.oil_bank.get(me.slot, 0))
			quiet = 0
			continue
		await _ticks(10)
		quiet += 10
		var now := 0
		for d: MatchDirector in Simulated.find_all(MatchDirector):
			now = int(d.oil_bank.get(me.slot, 0))
		if now > held:
			print("oil held %d now %d hp %d flow %.2f" % [held, now, pipe.hp, pipe.flow_left])
			leaked = true
			break
	_check(is_instance_valid(pipe) and quiet >= int(Rules.PIPE_FLOW * 120.0) + 30 and not leaked, "a damaged pipe adds no oil")
	Simulated.send_command(director.debug_fill_ore, [me.slot])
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
	_check(after > oil, "a finished pipe moves oil into the bank")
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
