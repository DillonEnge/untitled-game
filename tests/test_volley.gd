extends "res://tests/harness.gd"

# Four soldiers find the same target at the same moment. They must not shoot as one, and still about as often as before.


func _run() -> void:
	if not await _boot():
		return
	var side := 1.0 if me.slot == 0 else -1.0
	Simulated.send_command(director.debug_set_air, [Vector3.ZERO, 999.0, 0.0, 0.0])
	Simulated.send_command(director.debug_clear_trees, [Vector3(80.0 * side, 0.0, 0.0), 50.0])
	while _team(me.slot).size() < 4:
		Simulated.send_command(director.debug_spawn_soldier, [me.slot])
		await _ticks(4)
	var men := _team(me.slot).slice(0, 4)
	Simulated.send_command(director.debug_spawn_soldier, [1 - me.slot])
	await _ticks(6)
	var foe: Soldier = _team(1 - me.slot)[0]
	for i in 4:
		Simulated.send_command(director.debug_tough, [men[i]])
		await _teleport(men[i], Vector3(84.0 * side, 0.05, i * 3.0))
	# It has to last.
	Simulated.send_command(director.debug_tough, [foe])
	await _teleport(foe, Vector3(72.0 * side, 0.05, 4.5))
	var left: Array = men.map(func(s: Soldier) -> int: return s.rounds)
	var shots: Array[int] = []
	var ticks := 0
	while ticks < 1200 and is_instance_valid(foe):
		await physics_frame
		ticks += 1
		for i in 4:
			if men[i].rounds < left[i]:
				shots.append(Match.tick)
			left[i] = men[i].rounds
	var rate := float(Engine.physics_ticks_per_second)
	var span := (shots[-1] - shots[0]) / rate
	var same := 0
	var gaps := {}
	for i in range(1, shots.size()):
		same += 1 if shots[i] - shots[i - 1] <= 1 else 0
		gaps[shots[i] - shots[i - 1]] = true
	_check(shots.size() >= 20, "they shoot: %d times in %.1f s" % [shots.size(), span])
	_check(same < shots.size() * 0.3 and gaps.size() > 5, "not as one: %d of %d shots fell together, %d different gaps" % [same, shots.size(), gaps.size()])
	var each := span * 4.0 / shots.size()
	_check(each > 0.9 and each < 1.6, "each about as often as before: every %.2f s" % each)
	_finish("VOLLEY")


func _team(slot: int) -> Array:
	return Simulated.find_all(Soldier).filter(func(s: Soldier) -> bool: return s.team_slot == slot and s.hp > 0)
