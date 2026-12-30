extends "res://tests/harness.gd"

# New units ride the belt out of the side of the forge, drop off outside the base, and make room for the next one.


func _run() -> void:
	if not await _boot():
		return
	await _dismiss_workers()
	var rules: Rules = Simulated.find_all(Rules)[0]
	var home := Rules.BASE_X if me.slot == 0 else -Rules.BASE_X
	Simulated.send_command(director.debug_store, [me.slot, 40, Rules.CAN * 8])
	var had := Simulated.find_all(Soldier).size()
	for kind: String in ["W", "H", "S", "S", "H", "W"]:
		Simulated.send_command(director.debug_order, [me.slot, kind])
	await _until(func() -> bool: return not Simulated.find_all(Worker).is_empty(), 20.0)
	var worker: Worker = Simulated.find_all(Worker)[0]
	_check(worker.belt > 0.0 and absf(worker.position.x - home) < 0.1 and worker.position.z < -Rules.MACHINE_Z and worker.position.y > 0.5, "a new worker starts on the belt")
	Simulated.send_command(me.send_walk, [worker, Vector3(home, 0.0, -60.0)])
	var highest := 0.0
	var last := worker.position.z
	var back := false
	while worker.belt > 0.0:
		await physics_frame
		highest = maxf(highest, worker.position.y)
		back = back or worker.position.z > last + 0.01
		last = worker.position.z
	_check(not back and highest < 0.75, "the belt carries it straight out")
	_check(worker.position.z < -Rules.PAD.z - 5.0 and absf(worker.position.y - rules.floor_y(worker.position)) < 0.05, "it drops to the ground outside the base, at z %.1f" % worker.position.z)
	await _until(func() -> bool: return worker.position.z < -58.0, 8.0)
	_check(worker.position.z < -58.0, "an order it got on the belt is carried out")
	await _until(func() -> bool: return str(director.forge_queue.get(me.slot, "")) == "", 70.0)
	await _until(func() -> bool: return false, 14.0)
	var out: Array = Simulated.find_all(Humvee) + Simulated.find_all(Worker) + Simulated.find_all(Soldier).slice(had)
	_check(out.size() == 6, "all six came out")
	var clear := true
	for unit: Node3D in out:
		clear = clear and not (absf(unit.position.x - home) < 2.0 and unit.position.z > -Rules.BELT_END - Rules.BELT_REACH - 1.5 and unit.position.z < -Rules.PAD.z)
		for other: Node3D in out:
			clear = clear and (other == unit or unit.position.distance_to(other.position) > 0.8)
	for unit: Node3D in out:
		var ahead := -unit.global_basis.z
		_check(ahead.x * -signf(home) > 0.95 or unit == worker, "it faces the enemy: %s %.2f" % [unit.name, ahead.x])
	_check(clear, "they make room for the next one")
	var humvee: Humvee = Simulated.find_all(Humvee)[0]
	_check(not humvee.rolls and humvee.boardable(), "a humvee rolls clear by itself and can be boarded")
	# Into the nook between the forge and the belt, from the other side of the belt.
	for pad: float in [0.4, 1.5]:
		var at := Vector3(home - 8.0, 0.0, -31.0)
		var nook := Vector3(home + 1.65 + pad + 1.0, 0.0, -30.5)
		var steps := 0
		while at.distance_to(nook) > 0.5 and steps < 400:
			at = at.move_toward(rules.way(at, nook, pad), 0.2)
			steps += 1
			if absf(at.x - home) < 1.6 + pad * 0.5 and at.z > -37.2:
				steps = 1000
		_check(steps < 400, "a walk goes round the end of the belt, %d steps" % steps)
	_check(director.plan_error(me.slot, "M", Vector3(home, 0.0, -40.0)) != "", "nothing is built where units drop off")
	_finish("BELT")
